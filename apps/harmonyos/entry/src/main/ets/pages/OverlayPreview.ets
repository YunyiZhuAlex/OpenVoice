@Entry
@Component
struct OverlayPreview {
  @StorageLink('dictationState') dictationState: string = 'idle';
  @StorageLink('dictationError') dictationError: string = '';
  @StorageLink('dictationPartial') dictationPartial: string = '';
  @StorageLink('audioCaptureBytes') audioCaptureBytes: number = 0;
  @StorageLink('audioCaptureLevel') audioCaptureLevel: number = 0;

  build() {
    Row() {
      Column({ space: 7 }) {
        Text('OpenVoice · Dictate')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
        Text(this.dictationState === 'recording' ? 'Recording' :
          this.dictationState === 'connecting' ? 'Connecting to local Host' :
          this.dictationState === 'finishing' ? 'Processing local audio' :
          this.dictationState === 'error' ? 'Dictate failed' : 'Microphone off')
          .fontSize(13)
          .fontColor('#D7DCEC')
        Text(this.dictationState === 'error' ? this.dictationError :
          this.dictationPartial.length > 0 ? this.dictationPartial :
          this.dictationState === 'recording' ?
          this.audioCaptureBytes.toString() + ' bytes · input level ' + this.audioCaptureLevel.toFixed(1) + '%' :
          this.dictationState === 'finishing' ? 'Waiting for final text · use Cancel Dictate to discard' : 'Alt + Space to start')
          .fontSize(12)
          .fontColor('#D7DCEC')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text('Alt + Space')
        .margin({ left: 12 })
        .fontSize(12)
        .fontColor('#FFFFFF')
        .padding({ left: 12, right: 12, top: 7, bottom: 7 })
        .backgroundColor('#48537E')
        .borderRadius(14)
    }
    .justifyContent(FlexAlign.SpaceBetween)
    .width('100%')
    .height('100%')
    .padding({ left: 24, right: 24, top: 18, bottom: 18 })
    .backgroundColor('#303754')
    .borderRadius(24)
    .shadow({ radius: 18, color: '#33263250', offsetX: 0, offsetY: 6 })
  }
}
