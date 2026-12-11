@Component
export struct DiagnosticsPanel {
  @StorageLink('audioCaptureBytes') bytes: number = 0;
  @StorageLink('audioCaptureLevel') level: number = 0;
  @StorageLink('dictationTranscript') transcript: string = '';
  @StorageLink('dictationEvents') events: string = '';
  @StorageLink('textInsertionStatus') insertion: string = '';

  build() {
    Column({ space: 12 }) {
      Text('Diagnostics').fontSize(18).fontWeight(FontWeight.Medium)
      Text(this.bytes.toString() + ' PCM bytes · input level ' + this.level.toFixed(1) + '%').fontSize(12)
      Text(this.insertion).fontSize(12)
      Text(this.transcript).fontSize(13).copyOption(CopyOptions.LocalDevice)
      Text(this.events).fontSize(11).copyOption(CopyOptions.LocalDevice)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
