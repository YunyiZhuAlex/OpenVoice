import { abilityAccessCtrl, common, PermissionRequestResult, Permissions, wantAgent } from '@kit.AbilityKit';
import { audio } from '@kit.AudioKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from './BuildInfo';

const MICROPHONE_PERMISSION: Permissions = 'ohos.permission.MICROPHONE';

class AudioCapture {
  private capturer: audio.AudioCapturer | undefined;
  private ownerContext: common.UIAbilityContext | undefined;
  private backgroundTaskStarted: boolean = false;
  private backgroundTaskId: number | undefined;
  private taskListenerRegistered: boolean = false;
  private stopping: boolean = false;
  private closing: boolean = false;
  private startOperation: Promise<void> | undefined;
  private stopOperation: Promise<void> | undefined;
  private lastMetricsUpdate: number = 0;
  private lastMetricsLog: number = 0;
  private totalBytes: number = 0;
  private onPCM: ((buffer: ArrayBuffer) => void) | undefined;
  private onFailure: ((message: string) => void) | undefined;

  initialize(): void {
    AppStorage.setOrCreate('microphonePermissionStatus', 'unknown');
    AppStorage.setOrCreate('audioCaptureState', 'idle');
    AppStorage.setOrCreate('audioCaptureError', '');
    AppStorage.setOrCreate('audioCaptureBytes', 0);
    AppStorage.setOrCreate('audioCaptureLevel', 0);
  }

  get isRecording(): boolean {
    return this.capturer?.state === audio.AudioState.STATE_RUNNING && !this.stopping;
  }

  async refreshPermission(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const granted = await this.hasPermission(context);
      AppStorage.set('microphonePermissionStatus', granted ? 'granted' : 'not-granted');
      return granted;
    } catch (error) {
      AppStorage.set('microphonePermissionStatus', 'query-failed');
      throw error as Error;
    }
  }

  async requestPermission(context: common.UIAbilityContext): Promise<boolean> {
    AppStorage.set('microphonePermissionStatus', 'requesting');
    AppStorage.set('audioCaptureError', '');
    try {
      if (await this.hasPermission(context)) {
        AppStorage.set('microphonePermissionStatus', 'granted');
        return true;
      }

      const result = await (abilityAccessCtrl.createAtManager().requestPermissionsFromUser(
        context, [MICROPHONE_PERMISSION]) as Promise<PermissionRequestResult>);
      const granted = result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      AppStorage.set('microphonePermissionStatus', granted ? 'granted' : 'denied');
      if (!granted) {
        AppStorage.set('audioCaptureError', 'Microphone permission was not granted. Enable it in system Settings.');
      }
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s microphone permission granted=%{public}s',
        BUILD_LABEL, String(granted));
      return granted;
    } catch (error) {
      const details = error as BusinessError;
      const message = `Microphone permission request failed (${details.code ?? -1}): ${details.message ?? String(error)}`;
      AppStorage.set('microphonePermissionStatus', 'request-failed');
      AppStorage.set('audioCaptureError', message);
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s %{public}s', BUILD_LABEL, message);
      return false;
    }
  }

  private async hasPermission(context: common.UIAbilityContext): Promise<boolean> {
    const accessTokenId = context.applicationInfo.accessTokenId;
    const result = await abilityAccessCtrl.createAtManager().checkAccessToken(
      accessTokenId, MICROPHONE_PERMISSION);
    return result === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
  }

  async start(context: common.UIAbilityContext, onPCM?: (buffer: ArrayBuffer) => void,
    onFailure?: (message: string) => void): Promise<void> {
    if (this.closing) {
      throw new Error('Application is exiting');
    }
    if (this.startOperation) {
      return this.startOperation;
    }
    if (this.stopOperation || this.backgroundTaskStarted && !this.isRecording) {
      throw new Error('Audio capture is already changing state');
    }
    if (this.isRecording) {
      return;
    }
    if (this.capturer) {
      throw new Error('Previous audio capture must be released before starting');
    }

    this.onPCM = onPCM;
    this.onFailure = onFailure;
    const operation = this.startInternal(context);
    this.startOperation = operation;
    try {
      await operation;
    } finally {
      if (this.startOperation === operation) {
        this.startOperation = undefined;
      }
    }
  }

  async stop(): Promise<void> {
    if (this.startOperation) {
      await this.startOperation.catch(() => undefined);
    }
    if (this.stopOperation) {
      return this.stopOperation;
    }
    const operation = this.stopInternal();
    this.stopOperation = operation;
    try {
      await operation;
    } finally {
      if (this.stopOperation === operation) {
        this.stopOperation = undefined;
      }
    }
  }

  async shutdown(): Promise<void> {
    this.closing = true;
    await this.stop();
  }

  private async startInternal(context: common.UIAbilityContext): Promise<void> {
    AppStorage.set('audioCaptureState', 'starting');
    AppStorage.set('audioCaptureError', '');
    AppStorage.set('audioCaptureBytes', 0);
    AppStorage.set('audioCaptureLevel', 0);
    this.totalBytes = 0;
    this.lastMetricsUpdate = 0;
    this.lastMetricsLog = Date.now();

    let capturer: audio.AudioCapturer | undefined;
    try {
      if (!(await this.hasPermission(context))) {
        AppStorage.set('microphonePermissionStatus', 'not-requested');
        throw new Error('Microphone permission is required. Open the configuration window and enable the microphone.');
      }
      this.ensureNotClosing();
      capturer = await audio.createAudioCapturer({
        streamInfo: {
          samplingRate: audio.AudioSamplingRate.SAMPLE_RATE_16000,
          channels: audio.AudioChannel.CHANNEL_1,
          sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
          encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW
        },
        capturerInfo: {
          source: audio.SourceType.SOURCE_TYPE_MIC,
          capturerFlags: 0
        }
      });
      this.ensureNotClosing();
      this.capturer = capturer;
      this.ownerContext = context;
      capturer.on('readData', this.onReadData);
      capturer.on('stateChange', this.onStateChange);
      capturer.on('audioInterrupt', this.onAudioInterrupt);
      await capturer.start();
      this.ensureNotClosing();

      const recordingWant = await wantAgent.getWantAgent({
        wants: [{ bundleName: 'dev.openvoice.pc', abilityName: 'BootstrapAbility' }],
        actionType: wantAgent.OperationType.START_ABILITY,
        requestCode: 1,
        actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
      });
      this.ensureNotClosing();
      backgroundTaskManager.on('continuousTaskCancel', this.onTaskCancelled);
      this.taskListenerRegistered = true;
      const task = await backgroundTaskManager.startBackgroundRunning(context, ['audioRecording'], recordingWant);
      this.backgroundTaskStarted = true;
      this.backgroundTaskId = task.continuousTaskId;
      this.ensureNotClosing();
      if (capturer.state !== audio.AudioState.STATE_RUNNING) {
        throw new Error('Audio capture was interrupted during startup');
      }
      AppStorage.set('audioCaptureState', 'recording');
      hilog.info(LOG_DOMAIN, LOG_TAG,
        '%{public}s audio capture started: 16000 Hz mono PCM S16LE, background task active', BUILD_LABEL);
    } catch (error) {
      this.stopping = true;
      let cleanupMessage: string = '';
      try {
        await this.release(capturer, context);
      } catch (cleanupError) {
        cleanupMessage = `; cleanup failed: ${JSON.stringify(cleanupError)}`;
      } finally {
        this.stopping = false;
      }
      const details = error as BusinessError;
      const message = `Audio capture start failed (${details.code ?? -1}): ${details.message ?? String(error)}${cleanupMessage}`;
      AppStorage.set('audioCaptureState', 'error');
      AppStorage.set('audioCaptureError', message);
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s %{public}s', BUILD_LABEL, message);
      throw new Error(message);
    }
  }

  private async stopInternal(): Promise<void> {
    const capturer = this.capturer;
    const context = this.ownerContext;
    if (!capturer && !this.backgroundTaskStarted) {
      AppStorage.set('audioCaptureState', 'idle');
      return;
    }

    this.stopping = true;
    AppStorage.set('audioCaptureState', 'stopping');
    try {
      await this.release(capturer, context);
      AppStorage.set('audioCaptureState', 'idle');
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s audio capture stopped: bytes=%{public}d',
        BUILD_LABEL, this.totalBytes);
    } catch (error) {
      const details = error as BusinessError;
      const message = `Audio capture stop failed (${details.code ?? -1}): ${details.message ?? String(error)}`;
      AppStorage.set('audioCaptureState', 'error');
      AppStorage.set('audioCaptureError', message);
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s %{public}s', BUILD_LABEL, message);
      throw new Error(message);
    } finally {
      AppStorage.set('audioCaptureBytes', this.totalBytes);
      AppStorage.set('audioCaptureLevel', 0);
      this.stopping = false;
    }
  }

  private ensureNotClosing(): void {
    if (this.closing) {
      throw new Error('Application is exiting');
    }
  }

  private readonly onReadData = (buffer: ArrayBuffer): void => {
    this.onPCM?.(buffer);
    const samples = new DataView(buffer);
    let sumSquares: number = 0;
    let sampleCount: number = 0;
    for (let offset = 0; offset + 1 < buffer.byteLength; offset += 2) {
      const sample = samples.getInt16(offset, true) / 32768;
      sumSquares += sample * sample;
      sampleCount += 1;
    }

    this.totalBytes += buffer.byteLength;
    const now = Date.now();
    if (sampleCount > 0 && now - this.lastMetricsUpdate >= 500) {
      const level = Math.sqrt(sumSquares / sampleCount) * 100;
      AppStorage.set('audioCaptureBytes', this.totalBytes);
      AppStorage.set('audioCaptureLevel', Math.round(level * 10) / 10);
      this.lastMetricsUpdate = now;
    }
    if (now - this.lastMetricsLog >= 5000) {
      const level = sampleCount > 0 ? Math.sqrt(sumSquares / sampleCount) * 100 : 0;
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s audio data bytes=%{public}d levelPercentX10=%{public}d',
        BUILD_LABEL, this.totalBytes, Math.round(level * 10));
      this.lastMetricsLog = now;
    }
  };

  private readonly onStateChange = (state: audio.AudioState): void => {
    if ((state === audio.AudioState.STATE_STOPPED || state === audio.AudioState.STATE_PAUSED) &&
      this.capturer && !this.stopping) {
      void this.handleInterruption(`Audio capture interrupted (state ${state}).`);
    }
  };

  private readonly onAudioInterrupt = (event: audio.InterruptEvent): void => {
    if (!this.stopping && event.eventType === audio.InterruptType.INTERRUPT_TYPE_BEGIN &&
      (event.hintType === audio.InterruptHint.INTERRUPT_HINT_PAUSE ||
        event.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP ||
        event.hintType === audio.InterruptHint.INTERRUPT_HINT_MUTE)) {
      void this.handleInterruption(`Microphone interrupted (hint ${event.hintType}).`);
    }
  };

  private readonly onTaskCancelled = (info: backgroundTaskManager.ContinuousTaskCancelInfo): void => {
    if (!this.stopping && this.backgroundTaskStarted && info.id === this.backgroundTaskId) {
      this.backgroundTaskStarted = false;
      this.backgroundTaskId = undefined;
      void this.handleInterruption(`Background recording cancelled (reason ${info.reason}).`);
    }
  };

  private async handleInterruption(message: string): Promise<void> {
    hilog.warn(LOG_DOMAIN, LOG_TAG, '%{public}s %{public}s', BUILD_LABEL, message);
    this.onFailure?.(message);
    try {
      await this.stop();
      AppStorage.set('audioCaptureState', 'error');
      AppStorage.set('audioCaptureError', message);
    } catch (_) {
      // stop() reports cleanup failures without hiding their cause.
    }
  }

  private async release(capturer: audio.AudioCapturer | undefined,
    context: common.UIAbilityContext | undefined): Promise<void> {
    let failure: Error | undefined;
    if (this.taskListenerRegistered) {
      try {
        backgroundTaskManager.off('continuousTaskCancel', this.onTaskCancelled);
        this.taskListenerRegistered = false;
      } catch (error) {
        failure = error as Error;
      }
    }
    if (capturer) {
      try {
        capturer.off('readData', this.onReadData);
        capturer.off('stateChange', this.onStateChange);
        capturer.off('audioInterrupt');
      } catch (error) {
        failure = error as Error;
      }
      try {
        if (capturer.state === audio.AudioState.STATE_RUNNING ||
          capturer.state === audio.AudioState.STATE_PAUSED) {
          await capturer.stop();
        }
      } catch (error) {
        failure = error as Error;
      }
      try {
        await capturer.release();
        if (this.capturer === capturer) {
          this.capturer = undefined;
        }
      } catch (error) {
        if (!failure) {
          failure = error as Error;
        }
      }
    }

    if (this.backgroundTaskStarted && context) {
      try {
        await backgroundTaskManager.stopBackgroundRunning(context);
        this.backgroundTaskStarted = false;
        this.backgroundTaskId = undefined;
      } catch (error) {
        if (!failure) {
          failure = error as Error;
        }
      }
    }

    if (!this.capturer && !this.backgroundTaskStarted) {
      this.ownerContext = undefined;
      this.onPCM = undefined;
      this.onFailure = undefined;
    }
    if (failure) {
      throw failure;
    }
  }
}

export const audioCapture: AudioCapture = new AudioCapture();
