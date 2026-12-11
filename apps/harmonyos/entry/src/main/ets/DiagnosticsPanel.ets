import { armTextInsertionTest, cancelTextInsertionTest, DEFAULT_INSERTION_TEXT } from './TextInsertionTest';

@Component
export struct DiagnosticsPanel {
  @StorageLink('audioCaptureBytes') bytes: number = 0;
  @StorageLink('audioCaptureLevel') level: number = 0;
  @StorageLink('dictationTranscript') transcript: string = '';
  @StorageLink('dictationEvents') events: string = '';
  @StorageLink('textInsertionTestStatus') insertion: string = '';

  build() {
    Column({ space: 12 }) {
      Text('Diagnostics').fontSize(18).fontWeight(FontWeight.Medium)
      Text(this.bytes.toString() + ' PCM bytes · input level ' + this.level.toFixed(1) + '%').fontSize(12)
      Row({ space: 12 }) {
        Button('Arm fixed-text test').onClick(() => {
          try { armTextInsertionTest(DEFAULT_INSERTION_TEXT); }
          catch (error) { this.insertion = String(error); }
        })
        Button('Cancel test').onClick(() => { cancelTextInsertionTest(); })
      }
      Text(this.insertion).fontSize(12)
      Text(this.transcript).fontSize(13).copyOption(CopyOptions.LocalDevice)
      Text(this.events).fontSize(11).copyOption(CopyOptions.LocalDevice)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
