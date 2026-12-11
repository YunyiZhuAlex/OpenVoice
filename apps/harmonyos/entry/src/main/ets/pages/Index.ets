import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';
import { audioCapture } from '../AudioCapture';
import { HostRuntimePanel } from '../HostRuntimePanel';
import { cancelDictation } from '../DictateSession';
import {
  armTextInsertionTest,
  cancelTextInsertionTest,
  DEFAULT_INSERTION_TEXT,
  getTextInjectionStatus,
  hasTextInjectionAuthorization,
  requestTextInjectionAuthorization
} from '../TextInsertionTest';

@Entry
@Component
struct Index {
  @State selectedMode: string = 'Dictate';
  @State notice: string = 'Allow microphone access here, then press Alt + Space to start or stop capture.';
  @StorageLink('microphonePermissionStatus') microphonePermissionStatus: string = 'not-requested';
  @StorageLink('audioCaptureState') audioCaptureState: string = 'idle';
  @StorageLink('audioCaptureError') audioCaptureError: string = '';
  @StorageLink('audioCaptureBytes') audioCaptureBytes: number = 0;
  @StorageLink('audioCaptureLevel') audioCaptureLevel: number = 0;
  @StorageLink('textInsertionTestStatus') textInsertionTestStatus: string = 'Text insertion test is not armed.';
  @StorageLink('dictationState') dictationState: string = 'idle';
  @StorageLink('dictationError') dictationError: string = '';
  @StorageLink('dictationTranscript') dictationTranscript: string = '';
  @StorageLink('dictationEvents') dictationEvents: string = '';
  @StorageLink('dictationSentBytes') dictationSentBytes: number = 0;

  private selectMode(mode: string): void {
    this.selectedMode = mode;
    this.notice = mode === 'Dictate' ?
      'Press Alt + Space to start or stop microphone capture.' : mode + ' is not implemented.';
  }

  private async enableMicrophone(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (!hostContext) {
      throw new Error('The configuration ability context is unavailable.');
    }
    const granted = await audioCapture.requestPermission(hostContext as common.UIAbilityContext);
    this.notice = granted ? 'Microphone enabled. Press Alt + Space to start or stop capture.' :
      'Microphone permission is required for Dictate.';
  }

  private requestInputInjection(): void {
    if (hasTextInjectionAuthorization()) {
      this.textInsertionTestStatus = 'Input injection is authorized. You can arm the fixed-text test.';
      return;
    }
    const result = requestTextInjectionAuthorization();
    const status = getTextInjectionStatus();
    this.textInsertionTestStatus = 'Injection request=' + result.toString() +
      ', authorization status=' + status.toString() + '. Approve the system prompt and tap this button again to check.';
  }

  private armTextInsertion(): void {
    try {
      armTextInsertionTest(DEFAULT_INSERTION_TEXT);
    } catch (error) {
      const message = error instanceof Error ? error.message : JSON.stringify(error);
      this.textInsertionTestStatus = 'Unable to arm test: ' + message;
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s text insertion test arm failed: %{public}s',
        BUILD_LABEL, message);
    }
  }

  private openPlaceholder(section: string): void {
    this.notice = section + ' is not implemented. No data is loaded or saved.';
  }

  build() {
    Scroll() {
      Column({ space: 24 }) {
        Row() {
          Column({ space: 6 }) {
            Text('OpenVoice')
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor('#182039')
            Text('HarmonyOS PC · ' + BUILD_LABEL)
              .fontSize(14)
              .fontColor('#667085')
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Text('Dictate · CPU')
            .fontSize(13)
            .fontColor('#4454A6')
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor('#E9EDFF')
            .borderRadius(16)
        }
        .width('100%')

        Column({ space: 18 }) {
          Text('Speak your mind')
            .fontSize(22)
            .fontWeight(FontWeight.Medium)
            .fontColor('#182039')
          Text('Local Dictate · Translate and Agent are not implemented.')
            .fontSize(14)
            .fontColor('#667085')
          Row({ space: 12 }) {
            Button('Dictate', { type: ButtonType.Normal })
              .layoutWeight(1)
              .height(46)
              .borderRadius(12)
              .backgroundColor(this.selectedMode === 'Dictate' ? '#4758D6' : '#EDF0F7')
              .fontColor(this.selectedMode === 'Dictate' ? '#FFFFFF' : '#344054')
              .onClick(() => { this.selectMode('Dictate'); })
            Button('Translate', { type: ButtonType.Normal })
              .layoutWeight(1)
              .height(46)
              .borderRadius(12)
              .backgroundColor(this.selectedMode === 'Translate' ? '#4758D6' : '#EDF0F7')
              .fontColor(this.selectedMode === 'Translate' ? '#FFFFFF' : '#344054')
              .onClick(() => { this.selectMode('Translate'); })
            Button('Agent', { type: ButtonType.Normal })
              .layoutWeight(1)
              .height(46)
              .borderRadius(12)
              .backgroundColor(this.selectedMode === 'Agent' ? '#4758D6' : '#EDF0F7')
              .fontColor(this.selectedMode === 'Agent' ? '#FFFFFF' : '#344054')
              .onClick(() => { this.selectMode('Agent'); })
          }
          .width('100%')
          Row({ space: 8 }) {
            Text(this.audioCaptureState === 'recording' ? '●' : '○')
              .fontSize(12)
              .fontColor(this.audioCaptureState === 'recording' ? '#D92D20' : '#98A2B3')
            Text(this.audioCaptureState === 'recording' ? 'Recording' :
              this.audioCaptureState === 'starting' ? 'Starting microphone' :
              this.audioCaptureState === 'stopping' ? 'Stopping microphone' :
              this.audioCaptureState === 'error' ? 'Microphone error' : 'Idle · Microphone off')
              .fontSize(13)
              .fontColor('#667085')
              .layoutWeight(1)
          }
          .width('100%')
          Row({ space: 12 }) {
            Button(this.microphonePermissionStatus === 'granted' ? 'Microphone enabled' :
              this.microphonePermissionStatus === 'requesting' ? 'Requesting…' : 'Enable microphone')
              .enabled(this.microphonePermissionStatus !== 'requesting')
              .height(40)
              .borderRadius(10)
              .backgroundColor('#EDF0F7')
              .fontColor('#344054')
              .onClick(() => { void this.enableMicrophone(); })
            Text(this.audioCaptureBytes.toString() + ' bytes · input level ' +
              this.audioCaptureLevel.toFixed(1) + '%')
              .fontSize(12)
              .fontColor('#667085')
          }
          .width('100%')
          if (this.audioCaptureError.length > 0) {
            Text(this.audioCaptureError)
              .fontSize(12)
              .fontColor('#B42318')
              .width('100%')
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(24)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(18)

        Column({ space: 12 }) {
          Text('Cross-app text insertion · V1-D PoC')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor('#182039')
          Text('Request user-authorized key injection, arm a Unicode text sample, then press Alt + Space in another app.')
            .fontSize(13)
            .fontColor('#667085')
            .width('100%')
          Text('When used for voice results, this path replaces the system clipboard. The inserted text remains there; backup and restore are not available.')
            .fontSize(12)
            .fontColor('#667085')
            .width('100%')
          Row({ space: 12 }) {
            Button('Request injection access')
              .height(40)
              .borderRadius(10)
              .backgroundColor('#EDF0F7')
              .fontColor('#344054')
              .onClick(() => { this.requestInputInjection(); })
            Button('Arm fixed-text test')
              .height(40)
              .borderRadius(10)
              .backgroundColor('#4758D6')
              .fontColor('#FFFFFF')
              .onClick(() => { void this.armTextInsertion(); })
            Button('Cancel test')
              .height(40)
              .borderRadius(10)
              .backgroundColor('#EDF0F7')
              .fontColor('#344054')
              .onClick(() => { void cancelTextInsertionTest(); })
          }
          .width('100%')
          Text(this.textInsertionTestStatus)
            .fontSize(12)
            .fontColor('#667085')
            .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .padding(24)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(18)

        Column({ space: 14 }) {
          Row() {
            Text('Transcript')
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor('#182039')
            Blank()
            Text(this.dictationState).fontSize(12).fontColor('#667085')
          }
          .width('100%')
          Text(this.dictationTranscript.length > 0 ? this.dictationTranscript :
            'Start local Host below, then use Alt + Space in another app. Final text is pasted using the system clipboard.')
            .fontSize(14)
            .fontColor('#667085')
            .width('100%')
            .constraintSize({ minHeight: 100 })
            .padding(16)
            .backgroundColor('#F5F7FB')
            .borderRadius(12)
            .copyOption(CopyOptions.LocalDevice)
          Button('Cancel Dictate')
            .enabled(this.dictationState === 'connecting' || this.dictationState === 'recording' ||
              this.dictationState === 'finishing')
            .onClick(() => { void cancelDictation(); })
          if (this.dictationError.length > 0) {
            Text(this.dictationError).fontSize(12).fontColor('#B42318').width('100%')
          }
          if (this.dictationEvents.length > 0) {
            Text(this.dictationEvents).fontSize(10).fontColor('#667085').maxLines(10)
              .copyOption(CopyOptions.LocalDevice).width('100%')
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(24)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(18)

        HostRuntimePanel()

        Flex({ wrap: FlexWrap.Wrap }) {
          Button('Settings').margin({ right: 10, bottom: 10 })
            .backgroundColor('#E6EAF4').fontColor('#344054')
            .onClick(() => { this.openPlaceholder('Settings'); })
          Button('Models').margin({ right: 10, bottom: 10 })
            .backgroundColor('#E6EAF4').fontColor('#344054')
            .onClick(() => { this.openPlaceholder('Models'); })
          Button('History').margin({ right: 10, bottom: 10 })
            .backgroundColor('#E6EAF4').fontColor('#344054')
            .onClick(() => { this.openPlaceholder('History'); })
        }
        .width('100%')

        Column({ space: 10 }) {
          Text(this.notice)
            .fontSize(14)
            .fontColor('#344054')
            .width('100%')
          Text('Local Host session: ' + this.dictationState + ' · ' + this.dictationSentBytes.toString() + ' PCM bytes sent')
            .fontSize(13)
            .fontColor('#667085')
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
      }
      .width('100%')
      .constraintSize({ maxWidth: 900 })
      .padding(32)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F7FB')
  }
}
