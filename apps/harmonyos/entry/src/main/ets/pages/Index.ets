import { common } from '@kit.AbilityKit';
import { BUILD_LABEL } from '../BuildInfo';
import { audioCapture } from '../AudioCapture';
import { HostRuntimePanel } from '../HostRuntimePanel';
import { DiagnosticsPanel } from '../DiagnosticsPanel';
import { VoiceMode, cancelDictation, requestDictation } from '../DictateSession';
import { requestTextInjectionAuthorization } from '../TextInsertion';
import { openAgent } from '../entryability/AgentAbility';
import { openTranslate } from '../entryability/TranslateAbility';
import { trayState } from '../TrayState';

const LANGUAGES: SelectOption[] = [
  { value: 'English' },
  { value: 'Chinese (Simplified)' },
  { value: 'Chinese (Traditional)' },
  { value: 'Cantonese' },
  { value: 'Japanese' },
  { value: 'Korean' },
  { value: 'Spanish' },
  { value: 'French' },
  { value: 'German' },
  { value: 'Italian' },
  { value: 'Portuguese' },
  { value: 'Dutch' },
  { value: 'Russian' },
  { value: 'Polish' },
  { value: 'Czech' },
  { value: 'Ukrainian' },
  { value: 'Turkish' },
  { value: 'Arabic' },
  { value: 'Hebrew' },
  { value: 'Persian' },
  { value: 'Hindi' },
  { value: 'Bengali' },
  { value: 'Marathi' },
  { value: 'Gujarati' },
  { value: 'Urdu' },
  { value: 'Tamil' },
  { value: 'Telugu' },
  { value: 'Indonesian' },
  { value: 'Malay' },
  { value: 'Vietnamese' },
  { value: 'Thai' },
  { value: 'Burmese' },
  { value: 'Khmer' },
  { value: 'Tagalog' }
];
const CODES: string[] = ['en', 'zh', 'zh-Hant', 'yue', 'ja', 'ko', 'es', 'fr', 'de', 'it', 'pt', 'nl', 'ru', 'pl', 'cs', 'uk', 'tr', 'ar', 'he', 'fa', 'hi', 'bn', 'mr', 'gu', 'ur', 'ta', 'te', 'id', 'ms', 'vi', 'th', 'my', 'km', 'tl'];

@Entry
@Component
struct Index {
  @StorageLink('targetLanguage') target: string = 'en';
  @StorageLink('voiceMode') mode: string = 'transcribe';
  @StorageLink('clientTab') tab: number = 4;
  @StorageLink('clientNotice') notice: string = '';
  @StorageLink('hostMessage') hostMessage: string = 'Preparing local Host…';
  @StorageLink('dictationState') phase: string = 'idle';
  @StorageLink('microphonePermissionStatus') microphone: string = 'unknown';
  @StorageLink('hotkeyStatus') hotkey: string = 'Registering Alt+Space…';
  @StorageLink('inputInjectionStatus') injection: string = 'unknown';
  @State diagnostics: boolean = false;

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private async startMode(mode: VoiceMode): Promise<void> {
    try {
      if (this.phase === 'idle' || this.phase === 'complete' || this.phase === 'error') {
        await this.context().hideAbility();
      }
      await requestDictation(this.context(), mode);
    } catch (error) { this.notice = String(error); }
  }

  private async microphoneAccess(): Promise<void> {
    await audioCapture.requestPermission(this.context());
    trayState.refresh(this.context());
  }

  private injectionAccess(): void {
    try { requestTextInjectionAuthorization(() => trayState.refresh(this.context())); }
    catch (error) { this.notice = String(error); }
  }

  @Builder private unavailable(title: string, detail: string) {
    Column({ space: 14 }) {
      Text(title).fontSize(22).fontWeight(FontWeight.Medium)
      Text(detail).fontSize(14)
      Text('Not available in this release.').fontSize(13).fontColor('#667085')
    }.padding(32).width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder private section(title: string, detail: string) {
    Column({ space: 8 }) {
      Text(title).fontSize(18).fontWeight(FontWeight.Medium)
      Text(detail).fontSize(14)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder private settings() {
    Scroll() {
      Column({ space: 24 }) {
        this.section('Hotkeys', this.hotkey)
        this.section('Transcribe', 'Speech cleanup is enabled. Final text is pasted at the current caret and replaces the clipboard contents.')
        this.section('Agent', 'Ask by voice. Answers stay in the conversation until you clear it or quit.')
        Button('Agent Window').onClick(() => {
          void openAgent(this.context()).catch((error: Error) => { this.notice = String(error); });
        })
        this.section('Translation', 'Detect the source language automatically and translate into:')
        Select(LANGUAGES).selected(CODES.indexOf(this.target))
          .value(LANGUAGES[CODES.indexOf(this.target)].value)
          .onSelect((index: number) => { this.target = CODES[index]; })
        Button('Translate Window').onClick(() => {
          void openTranslate(this.context()).catch((error: Error) => { this.notice = String(error); });
        })
        this.section('Pause Detection', 'A 512 ms pause ends a sentence; 8 seconds without speech stops recording. Pause configuration is not available yet.')
        Divider()
        HostRuntimePanel()
        Divider()
        this.section('Permissions', 'Microphone: ' + this.microphone)
        Text('Microphone access lets OpenVoice capture your voice for local speech recognition.').fontSize(13)
        Text('Input injection pastes transcribed text into the active app using Ctrl+V and replaces the clipboard. OpenVoice does not capture or record your screen.').fontSize(13)
        Row({ space: 12 }) {
          Button('Microphone access').onClick(() => { void this.microphoneAccess(); })
          Button('Input injection access').onClick(() => { this.injectionAccess(); })
        }
        Text('Input injection: ' + this.injection).fontSize(13).width('100%')
        Text('Denied access can be retried here or enabled in system Settings. Clipboard reading is not requested.')
          .fontSize(13).width('100%')
        this.section('Language', 'English · language selection is not available yet.')
        Divider()
        Button(this.diagnostics ? 'Hide diagnostics' : 'Show diagnostics')
          .onClick(() => { this.diagnostics = !this.diagnostics; })
        if (this.diagnostics) { DiagnosticsPanel() }
      }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 10 }) {
        Image($r('app.media.app_icon')).width(30).height(30)
        Text('OpenVoice').fontSize(24).fontWeight(FontWeight.Bold)
        Blank()
        Text(BUILD_LABEL).fontSize(11).fontColor('#667085')
      }.width('100%').padding({ left: 24, right: 24, top: 20 })
      Row({ space: 12 }) {
        Button(this.phase === 'recording' && this.mode === 'transcribe' ? 'Stop Transcribe' : 'Transcribe · Alt+Space')
          .enabled(this.phase !== 'finishing' && this.phase !== 'connecting')
          .onClick(() => { void this.startMode('transcribe'); })
        Button(this.phase === 'recording' && this.mode === 'translate' ? 'Stop Translate' : 'Translate · Alt+Shift+Space')
          .enabled(this.phase !== 'finishing' && this.phase !== 'connecting')
          .onClick(() => { void this.startMode('translate'); })
        Button(this.phase === 'recording' && this.mode === 'agent' ? 'Stop Agent' : 'Agent · Ctrl+Alt+Space')
          .enabled(this.phase !== 'finishing' && this.phase !== 'connecting')
          .onClick(() => { void this.startMode('agent'); })
        if (this.phase === 'recording' || this.phase === 'finishing' || this.phase === 'connecting') {
          Button('Cancel').onClick(() => { void cancelDictation(); })
        }
      }.width('100%').padding({ left: 24, right: 24 })
      Text(this.hostMessage + ' · ' + this.phase).fontSize(13).width('100%').padding({ left: 24, right: 24 })
      if (this.notice.length > 0) { Text(this.notice).fontSize(13).padding({ left: 24, right: 24 }) }
      Tabs({ barPosition: BarPosition.Start, index: this.tab }) {
        TabContent() { this.unavailable('Vocabulary', 'Personal words, aliases and shortcuts will appear here. No vocabulary is stored yet.') }
          .tabBar('Vocabulary')
        TabContent() { this.unavailable('History', 'Dictation history is not stored. This page will hold optional local history.') }
          .tabBar('History')
        TabContent() { this.unavailable('Notes & Tools', 'Notes folders and tools are not connected in this release.') }
          .tabBar('Notes & Tools')
        TabContent() {
          Column({ space: 16 }) {
            this.section('Model', 'CPU inference on this PC · external model files, bundled runtime.')
            Text('Speech · Qwen3-ASR-1.7B').fontSize(16)
            Text('Text · Qwen3-4B-Instruct-2507').fontSize(16)
            Text(this.hostMessage).fontSize(14)
            Text('Download, removal and provider configuration are not available yet.').fontSize(13)
          }.padding(24).width('100%').alignItems(HorizontalAlign.Start)
        }.tabBar('Model')
        TabContent() { this.settings() }.tabBar('Settings')
      }.barMode(BarMode.Fixed).layoutWeight(1).onChange((index: number) => { this.tab = index; })
    }.width('100%').height('100%')
  }
}
