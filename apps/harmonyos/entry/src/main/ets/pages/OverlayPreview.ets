import { fitOverlay } from '../OverlayState';
import { cancelDictation, confirmDraft, stopDictation } from '../DictateSession';

@Entry
@Component
struct OverlayPreview {
  @StorageLink('draftText') draft: string = '';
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
            .fontColor('#FFFFFF').layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.phase === 'recording' && this.feedback.length === 0) {
            Button('Stop').fontSize(13).onClick(() => { void stopDictation(); })
          } else if (this.phase !== 'draft') {
            Text(AppStorage.get<string>(this.mode + 'Shortcut') ?? '').fontSize(12).fontColor('#D7DCEC')
          }
        }.width('100%')
        Text(this.feedback === 'permission' ? 'Permission required' :
          this.feedback === 'result' ? 'Inserted' : this.feedback === 'error' ? 'Session error' :
          this.phase === 'draft' ? 'Focus your editor, then insert at the current caret' :
          this.phase === 'recording' ? 'Listening' : this.phase === 'finishing' ? 'Finishing' : 'Connecting')
          .fontSize(13).fontColor(this.feedback === 'error' ? '#FFB4AB' : '#D7DCEC').width('100%')
        if (this.phase === 'draft' && !this.feedback) {
          Scroll() {
            Text(this.draft).fontSize(15).fontColor('#FFFFFF').width('100%')
          }.width('100%').constraintSize({ maxHeight: 160 })
          Row({ space: 10 }) {
            Button('Discard').layoutWeight(1).fontSize(13).onClick(() => { void cancelDictation(); })
            Button('Insert').layoutWeight(1).fontSize(13).onClick(() => { void confirmDraft(); })
          }.width('100%')
        } else {
          Text(this.feedback.length > 0 ? this.text : this.partial.length > 0 ? this.partial :
          this.draft ? this.draft :
          this.phase === 'recording' ? 'Speak naturally. Use Stop when finished.' :
          this.phase === 'finishing' ? 'Processing on this PC…' : 'Preparing your session…')
          .fontSize(15).fontColor('#FFFFFF').maxLines(this.feedback.length === 0 || this.feedback === 'permission' ? 6 : 4)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
        }
      }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
        .width('100%').padding(18)
        .onSizeChange((_oldSize, size) => {
          fitOverlay(Math.ceil(this.getUIContext().vp2px(size.height as number)));
        })
    }.width('100%').height('100%').scrollBar(BarState.Off)
      .backgroundColor('#303754').borderRadius(24)
  }
}
