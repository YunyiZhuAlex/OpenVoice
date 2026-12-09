@Entry
@Component
struct OverlayPreview {
  build() {
    Row() {
      Column({ space: 7 }) {
        Text('OpenVoice Preview')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
        Text('No audio is captured.')
          .fontSize(13)
          .fontColor('#D7DCEC')
      }
      .alignItems(HorizontalAlign.Start)
      Blank()
      Text('Alt + Space')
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
