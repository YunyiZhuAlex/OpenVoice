import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import runtime from 'libhostruntime.so';
import { LOG_DOMAIN, LOG_TAG } from './BuildInfo';
import { hostRuntime } from './HostRuntime';

@Component
export struct HostRuntimePanel {
  @State status: string = 'Local Host is stopped. Start it before using Dictate.';
  @State busy: boolean = false;
  @State runChecks: boolean = false;
  @State details: string = '';
  private timer: number = -1;
  private startFailed: boolean = false;

  aboutToAppear(): void {
    this.timer = setInterval(() => {
      if (this.busy || this.startFailed) {
        return;
      }
      const state = runtime.hostStatus();
      this.status = state.pid > 0 ? 'Python process PID ' + state.pid.toString() +
        '. See host/host.log and host/check.json for readiness and checks.' :
        'Local Host stopped. Exit code: ' + state.exitCode.toString() + '. See host/host.log.';
    }, 1000);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private async start(): Promise<void> {
    this.busy = true;
    this.startFailed = false;
    this.status = 'Preparing bundled OHOS Python and Host...';
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const pid = await hostRuntime.start(context, this.runChecks);
      this.status = 'Python launched PID ' + pid.toString() + '. Model loading is not yet confirmed.';
    } catch (error) {
      this.startFailed = true;
      this.status = error instanceof Error ? error.message : JSON.stringify(error);
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Host startup preparation failed: %{public}s', this.status);
    } finally {
      this.busy = false;
    }
  }

  private stop(): void {
    this.startFailed = false;
    this.status = 'Stopping local Host...';
    hostRuntime.stop();
  }

  private readLogs(): void {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const parts: string[] = [];
      for (const name of ['host.log', 'asr.log', 'llm.log', 'check.json']) {
        const path = context.filesDir + '/host/' + name;
        if (fileIo.accessSync(path)) {
          const length = fileIo.statSync(path).size;
          parts.push(name + '\n' + fileIo.readTextSync(path, { offset: Math.max(0, length - 4096), length: 4096 }));
        }
      }
      this.details = parts.join('\n\n');
    } catch (error) {
      this.details = error instanceof Error ? error.message : JSON.stringify(error);
    }
  }

  build() {
    Column({ space: 12 }) {
      Text('Local CPU Host').fontSize(17).fontWeight(FontWeight.Medium).fontColor('#182039')
      Text('Uses existing local GGUF files. Starts the local /v1/listen service.')
        .fontSize(13).fontColor('#667085')
      Row({ space: 12 }) {
        Checkbox().select(this.runChecks).enabled(!this.busy)
          .onChange((value: boolean) => { this.runChecks = value; })
        Text('Run bundled audio/model checks after startup').fontSize(13).fontColor('#344054')
      }
      Row({ space: 12 }) {
        Button('Start local Host').enabled(!this.busy)
          .onClick(() => { void this.start(); })
        Button('Stop Host').onClick(() => { this.stop(); })
        Button('Read runtime logs').onClick(() => { this.readLogs(); })
      }
      Text(this.status).fontSize(12).fontColor('#667085').width('100%')
      if (this.details.length > 0) {
        Text(this.details).fontSize(11).fontColor('#344054').width('100%')
          .copyOption(CopyOptions.LocalDevice)
      }
    }
    .alignItems(HorizontalAlign.Start)
    .padding(24)
    .width('100%')
    .backgroundColor('#FFFFFF')
    .borderRadius(18)
  }
}
