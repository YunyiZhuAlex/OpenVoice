import { fitOverlay } from '../OverlayState';
import { stopDictation } from '../DictateSession';

@Entry
@Component
struct OverlayPreview {
  @StorageLink('voiceMode') mode: string = 'transcribe';
  @StorageLink('dictationState') phase: string = 'idle';
  @StorageLink('dictationPartial') partial: string = '';
  @StorageLink('overlayFeedbackKind') feedback: string = '';
  @StorageLink('overlayFeedbackText') text: string = '';

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row({ space: 10 }) {
          Image($r('app.media.app_icon')).width(24).height(24)
          Text(this.mode === 'agent' ? 'OpenVoice · Agent' : this.mode === 'translate' ? 'OpenVoice · Translate' : 'OpenVoice · Transcribe').fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
          Blank()
          if (this.phase === 'recording' && this.feedback.length === 0) {
            Button('Stop').fontSize(13).onClick(() => { void stopDictation(); })
          } else {
            Text(this.mode === 'agent' ? 'Ctrl+Alt+Space' : this.mode === 'translate' ? 'Alt+Shift+Space' : 'Alt+Space').fontSize(12).fontColor('#D7DCEC')
          }
        }.width('100%')
        Text(this.feedback === 'permission' ? 'Permission required' :
          this.feedback === 'result' ? 'Inserted' : this.feedback === 'error' ? 'Session error' :
          this.phase === 'recording' ? 'Listening' : this.phase === 'finishing' ? 'Finishing' : 'Connecting')
          .fontSize(13).fontColor(this.feedback === 'error' ? '#FFB4AB' : '#D7DCEC').width('100%')
        Text(this.feedback.length > 0 ? this.text : this.partial.length > 0 ? this.partial :
          this.phase === 'recording' ? 'Speak naturally. Stop with the shortcut or the Stop button.' :
          this.phase === 'finishing' ? 'Processing on this PC…' : 'Preparing your session…')
          .fontSize(15).fontColor('#FFFFFF').maxLines(this.feedback.length === 0 || this.feedback === 'permission' ? 6 : 4)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
      }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
        .width('100%').padding(18)
        .onSizeChange((_oldSize, size) => {
          fitOverlay(Math.ceil(this.getUIContext().vp2px(size.height as number)));
        })
    }.width('100%').height('100%').scrollBar(BarState.Off)
      .backgroundColor('#303754').borderRadius(24)
  }
}
