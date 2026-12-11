import { pasteboard } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import textInput from 'libtextinject.so';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from './BuildInfo';

export const DEFAULT_INSERTION_TEXT: string = 'OpenVoice 跨应用文本输入测试 — Hello, 世界！\n第二行：HarmonyOS PC 🙂';

let pendingText: string | undefined;
let inserting: boolean = false;

export function initializeTextInsertionTest(): void {
  AppStorage.setOrCreate('textInsertionTestStatus', 'No text insertion is armed.');
}

export function requestTextInjectionAuthorization(): number {
  if (hasTextInjectionAuthorization()) { return 0; }
  if (AppStorage.get<string>('inputInjectionStatus') === 'requesting') { return 0; }
  AppStorage.setOrCreate('inputInjectionStatus', 'requesting');
  const result = textInput.requestInjectionAuthorization((_status: number) => {
    refreshTextInjectionAuthorization();
  });
  if (result !== 0) {
    refreshTextInjectionAuthorization();
    AppStorage.setOrCreate('clientNotice', 'Input injection request returned ' + result.toString() + '. Check Permissions.');
  }
  hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s input injection request result=%{public}d', BUILD_LABEL, result);
  return result;
}

export function getTextInjectionStatus(): string {
  const result = textInput.getInjectionStatus();
  return 'query=' + result.result.toString() + ', status=' + result.status.toString();
}

export function hasTextInjectionAuthorization(): boolean {
  const result = textInput.getInjectionStatus();
  AppStorage.setOrCreate('inputInjectionStatus', result.result !== 0 ? 'query-failed' :
    result.status === 2 ? 'granted' : result.status === 1 ? 'requesting' : 'not-granted');
  return result.result === 0 && result.status === 2;
}

export function refreshTextInjectionAuthorization(): void {
  hasTextInjectionAuthorization();
}

export function isTextInsertionTestActive(): boolean {
  return pendingText !== undefined || inserting;
}

export function armTextInsertionTest(text: string): void {
  if (pendingText !== undefined || inserting) {
    throw new Error('A text insertion is already armed or running.');
  }
  if (AppStorage.get('audioCaptureState') !== 'idle') {
    throw new Error('Stop microphone capture before arming text insertion.');
  }
  const state = AppStorage.get<string>('dictationState');
  if (state === 'connecting' || state === 'recording' || state === 'finishing') {
    throw new Error('Finish or cancel Dictate before arming text insertion.');
  }
  if (text.length === 0) {
    throw new Error('Text to insert must not be empty.');
  }
  if (!hasTextInjectionAuthorization()) {
    throw new Error('Approve input injection before arming text insertion. The clipboard has not been changed.');
  }

  pendingText = text;
  AppStorage.set('textInsertionTestStatus',
    'Armed. Alt + Space will replace the system clipboard with this text, then paste it into the focused app.');
  hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s text insertion armed utf16Length=%{public}d',
    BUILD_LABEL, text.length);
}

export function cancelTextInsertionTest(): void {
  if (inserting) {
    return;
  }
  if (pendingText === undefined) {
    AppStorage.set('textInsertionTestStatus', 'No text insertion is armed.');
    return;
  }

  pendingText = undefined;
  AppStorage.set('textInsertionTestStatus', 'Text insertion cancelled. The clipboard was not changed.');
  hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s armed text insertion cancelled', BUILD_LABEL);
}

export async function insertTextToCurrentField(text: string, canInsert: () => boolean = () => true): Promise<void> {
  if (text.length === 0) {
    throw new Error('Text to insert must not be empty.');
  }
  if (inserting) {
    throw new Error('A text insertion is already running.');
  }
  inserting = true;
  try {
    if (!canInsert()) { throw new Error('Text insertion was cancelled.'); }
    // Check immediately before touching the clipboard. If authorization is
    // missing or was revoked, leave the user's clipboard unchanged.
    if (!hasTextInjectionAuthorization()) {
      throw new Error('Input injection is not authorized. The clipboard has not been changed.');
    }

    const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    const property = pasteData.getProperty();
    property.shareOption = pasteboard.ShareOption.LOCALDEVICE;
    pasteData.setProperty(property);
    await pasteboard.getSystemPasteboard().setData(pasteData);

    if (!canInsert()) { throw new Error('Text insertion was cancelled after the clipboard update.'); }

    AppStorage.set('textInsertionTestStatus', 'Clipboard updated. Sending Ctrl + V to the focused app.');
    const result = textInput.injectCtrlV();
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s Ctrl+V injection result=%{public}d', BUILD_LABEL, result);
    if (result !== 0) {
      const message = 'Ctrl + V failed with code ' + result.toString() +
        '. The clipboard now contains the text to insert. Unexpected injection failures cannot be rolled back without clipboard read access.';
      AppStorage.set('textInsertionTestStatus', message);
      throw new Error(message);
    }

    AppStorage.set('textInsertionTestStatus',
      'Ctrl + V sent. Check the focused app. The text remains on the system clipboard.');
  } catch (error) {
    const message = error instanceof Error ? error.message : JSON.stringify(error);
    hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s text insertion failed: %{public}s',
      BUILD_LABEL, message);
    throw new Error(message);
  } finally {
    inserting = false;
  }
}

export async function executeTextInsertionTest(): Promise<void> {
  const text = pendingText;
  if (text === undefined || inserting) {
    return;
  }

  pendingText = undefined;
  try {
    await insertTextToCurrentField(text);
  } catch (error) {
    const message = error instanceof Error ? error.message : JSON.stringify(error);
    AppStorage.set('textInsertionTestStatus', message);
    hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s armed text insertion failed: %{public}s',
      BUILD_LABEL, message);
  }
}
