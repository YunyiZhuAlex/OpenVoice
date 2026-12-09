import { hilog } from '@kit.PerformanceAnalysisKit';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';

@Entry
@Component
struct Index {
  @State selectedMode: string = 'Dictate';
  @State notice: string = 'Choose a mode to inspect this UI. Voice features are not implemented in V0.';
  @State clickCount: number = 0;

  private selectMode(mode: string): void {
    this.selectedMode = mode;
    this.notice = mode + ' is not implemented in V0. The microphone remains off.';
    this.recordClick(mode);
  }

  private openPlaceholder(section: string): void {
    this.notice = section + ' is not implemented in V0. No data is loaded or saved.';
    this.recordClick(section);
  }

  private recordClick(action: string): void {
    this.clickCount += 1;
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s click=%{public}s count=%{public}d',
      BUILD_LABEL, action, this.clickCount);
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
          Text('UI preview')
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
          Text('Voice input, translation and answers — coming to HarmonyOS PC.')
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
            Text('●').fontSize(12).fontColor('#98A2B3')
            Text('Idle · Microphone off · Recording not implemented')
              .fontSize(13)
              .fontColor('#667085')
              .layoutWeight(1)
          }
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
            Text('Not implemented').fontSize(12).fontColor('#667085')
          }
          .width('100%')
          Text('No transcript. V0 does not capture audio, recognize speech or contact a Host.')
            .fontSize(14)
            .fontColor('#667085')
            .width('100%')
            .constraintSize({ minHeight: 100 })
            .padding(16)
            .backgroundColor('#F5F7FB')
            .borderRadius(12)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(24)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(18)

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
          Text('Host: not connected · Connection not implemented')
            .fontSize(13)
            .fontColor('#667085')
          Text('UI interactions: ' + this.clickCount.toString())
            .fontSize(12)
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
