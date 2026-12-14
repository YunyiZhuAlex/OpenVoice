import { AbilityConstant, contextConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { statusBarManager } from '@kit.DeskTopExtensionKit';
import { inputConsumer, KeyCode } from '@kit.InputKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';
import { audioCapture } from '../AudioCapture';
import { hostRuntime } from '../HostRuntime';
import { VoiceMode, initializeDictation, requestDictation, setDictationStateListener, shutdownDictation } from '../DictateSession';
import { waitForOverlayWindow } from '../OverlayState';
import { refreshTextInjectionAuthorization } from '../TextInsertion';
import { openAgent } from './AgentAbility';
import { openTranslate } from './TranslateAbility';
import { trayState } from '../TrayState';

const OVERLAY_WANT: Want = {
  bundleName: 'dev.openvoice.pc',
  moduleName: 'entry',
  abilityName: 'OverlayAbility'
};

interface Shortcut {
  mode: VoiceMode;
  label: string;
  options: inputConsumer.HotkeyOptions;
  callback: () => void;
}

export default class EntryAbility extends UIAbility {
  private registered: Shortcut[] = [];
  private destroyed: boolean = false;

  private shortcut(mode: VoiceMode, label: string, keys: number[]): Shortcut {
    return { mode, label, options: { preKeys: keys, finalKey: KeyCode.KEYCODE_SPACE, isRepeat: false },
      callback: () => { void this.toggleRecording(mode); } };
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onCreate', BUILD_LABEL);
    PersistentStorage.persistProp('insertMode', 'asYouSpeak');
    const settings = preferences.getPreferencesSync(this.context, { name: 'translation' });
    AppStorage.setOrCreate('targetLanguage', settings.getSync('targetLanguage', 'en') as string);
    initializeDictation();
    audioCapture.initialize();
    refreshTextInjectionAuthorization();
    AppStorage.setOrCreate('clientTab', 4);
    AppStorage.setOrCreate('clientNotice', '');
    AppStorage.setOrCreate('hotkeyStatus', 'Registering shortcuts…');
    hostRuntime.onStateChange = () => trayState.refresh(this.context);
    setDictationStateListener(() => trayState.refresh(this.context));
    hostRuntime.initialize(this.context);
    void audioCapture.refreshPermission(this.context).catch((error: Error) => {
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s microphone permission check failed: %{public}s',
        BUILD_LABEL, JSON.stringify(error));
    });
    statusBarManager.on('statusBarIconClick', () => {
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s tray icon clicked', BUILD_LABEL);
      this.showConfiguration('tray icon');
    });
    statusBarManager.on('rightMenuClick', (event) => {
      const menuCode = event.data?.['menuCode'] as string | undefined;
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s tray menu clicked: %{public}s', BUILD_LABEL, String(menuCode));
      if (menuCode === 'conversation') {
        void openAgent(this.context).catch((error: Error) => hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s', String(error)));
        return;
      }
      if (menuCode === 'translations') {
        void openTranslate(this.context).catch((error: Error) => hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s', String(error)));
        return;
      }
      if (menuCode === 'transcribe' || menuCode === 'translate' || menuCode === 'agent') {
        void this.toggleRecording(menuCode);
        return;
      }
      AppStorage.set('clientTab', 4);
      AppStorage.set('clientNotice', '');
      void this.showConfiguration('tray menu');
    });
    this.prepareOverlay();
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onNewWant', BUILD_LABEL);
    if (want.parameters?.['openConfiguration'] === true) {
      void this.showConfiguration('application launch');
    }
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onDestroy', BUILD_LABEL);
    this.destroyed = true;
    void shutdownDictation();
    setDictationStateListener(undefined);
    hostRuntime.onStateChange = undefined;
    hostRuntime.shutdown();
    void audioCapture.shutdown().catch((error: Error) => {
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s audio cleanup on destroy failed: %{public}s',
        BUILD_LABEL, JSON.stringify(error));
    });
    this.registered.forEach((shortcut: Shortcut) => {
      try {
        inputConsumer.off('hotkeyChange', shortcut.options, shortcut.callback);
      } catch (error) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'Hotkey unregister failed: %{public}s', String(error));
      }
    });
    this.registered = [];
    statusBarManager.off('statusBarIconClick');
    statusBarManager.off('rightMenuClick');
    trayState.registered = false;
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s onWindowStageCreate', BUILD_LABEL);
    windowStage.loadContent('pages/Index', (error) => {
      if (error.code) {
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s loadContent failed code=%{public}d', BUILD_LABEL, error.code);
        return;
      }
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s content loaded', BUILD_LABEL);
      windowStage.getMainWindow().then((mainWindow) => {
        mainWindow.on('windowWillClose', () => this.hideConfiguration());
        hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s close-to-hide handler registered', BUILD_LABEL);
      }).catch((error: Error) => {
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s main window lookup failed: %{public}s',
          BUILD_LABEL, JSON.stringify(error));
      });
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s onWindowStageDestroy', BUILD_LABEL);
  }

  onForeground(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s onForeground', BUILD_LABEL);
    refreshTextInjectionAuthorization();
    void audioCapture.refreshPermission(this.context).then(() => {
      if (!this.destroyed) { trayState.refresh(this.context); }
    }).catch((error: Error) => {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Permission refresh failed: %{public}s', String(error));
    });
  }

  onBackground(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s onBackground', BUILD_LABEL);
  }

  private async showConfiguration(source: string): Promise<void> {
    try {
      await this.context.showAbility();
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s showAbility source=%{public}s', BUILD_LABEL, source);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s showAbility failed: %{public}s',
        BUILD_LABEL, JSON.stringify(error));
    }
  }

  private async hideConfiguration(): Promise<boolean> {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s configuration window close requested', BUILD_LABEL);
    try {
      await this.context.hideAbility();
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s configuration hidden; tray process retained', BUILD_LABEL);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s hideAbility failed: %{public}s',
        BUILD_LABEL, JSON.stringify(error));
    }
    return true;
  }

  private async prepareOverlay(): Promise<void> {
    try {
      await Promise.all([
        waitForOverlayWindow(),
        this.context.startAbility(OVERLAY_WANT, {
          processMode: contextConstant.ProcessMode.ATTACH_TO_STATUS_BAR_ITEM,
          startupVisibility: contextConstant.StartupVisibility.STARTUP_HIDE,
          windowCreateParams: {
            excludeFromDock: true,
            excludeFromRecent: true
          }
        })
      ]);
      if (this.destroyed) {
        return;
      }

      const systemHotkeys = await inputConsumer.getAllSystemHotkeys();
      if (this.destroyed) {
        return;
      }
      const shortcuts: Shortcut[] = [
        this.shortcut('transcribe', 'Alt+Space', [KeyCode.KEYCODE_ALT_LEFT]),
        this.shortcut('translate', 'Alt+Shift+Space', [KeyCode.KEYCODE_ALT_LEFT, KeyCode.KEYCODE_SHIFT_LEFT]),
        this.shortcut('agent', 'Ctrl+Alt+Space', [KeyCode.KEYCODE_CTRL_LEFT, KeyCode.KEYCODE_ALT_LEFT])
      ];
      const status: string[] = [];
      shortcuts.forEach((item: Shortcut) => {
        const label = item.mode + ' · ' + item.label;
        AppStorage.setOrCreate(item.mode + 'Shortcut', '');
        const keys = item.options.preKeys;
        if (systemHotkeys.some((h) => h.finalKey === item.options.finalKey &&
          h.preKeys.length === keys.length && h.preKeys.every((key) => keys.includes(key)))) {
          status.push(label + ' conflicts with a system shortcut');
          return;
        }
        try {
          inputConsumer.on('hotkeyChange', item.options, item.callback);
          this.registered.push(item);
          AppStorage.set(item.mode + 'Shortcut', item.label);
          status.push(label + ' registered');
        } catch (error) {
          status.push(label + ' unavailable: ' + (error as BusinessError).message);
        }
      });
      AppStorage.set('hotkeyStatus', status.join('\n'));
      trayState.refresh(this.context);
    } catch (error) {
      const details = error as BusinessError;
      AppStorage.set('hotkeyStatus', 'Hotkey registration failed: ' + (details.message ?? String(error)));
      hilog.error(LOG_DOMAIN, LOG_TAG,
        '%{public}s Overlay/hotkey setup failed code=%{public}d message=%{public}s',
        BUILD_LABEL, details.code ?? -1, details.message ?? String(error));
    }
  }

  private async toggleRecording(mode: VoiceMode): Promise<void> {
    if (this.destroyed) { return; }
    try {
      await requestDictation(this.context, mode);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s dictation toggle failed: %{public}s',
        BUILD_LABEL, JSON.stringify(error));
    }
  }

}
