import { AbilityConstant, contextConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { statusBarManager } from '@kit.DeskTopExtensionKit';
import { inputConsumer, KeyCode } from '@kit.InputKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';
import { audioCapture } from '../AudioCapture';
import { hostRuntime } from '../HostRuntime';
import { initializeDictation, isDictationActive, requestDictation, setDictationStateListener, shutdownDictation } from '../DictateSession';
import { waitForOverlayWindow } from '../OverlayState';
import { executeTextInsertionTest, initializeTextInsertionTest, isTextInsertionTestActive, refreshTextInjectionAuthorization } from '../TextInsertionTest';
import { trayState } from '../TrayState';

const OVERLAY_WANT: Want = {
  bundleName: 'dev.openvoice.pc',
  moduleName: 'entry',
  abilityName: 'OverlayAbility'
};

const GLOBAL_HOTKEY: inputConsumer.HotkeyOptions = {
  preKeys: [KeyCode.KEYCODE_ALT_LEFT],
  finalKey: KeyCode.KEYCODE_SPACE,
  isRepeat: false
};

export default class EntryAbility extends UIAbility {
  private hotkeyRegistered: boolean = false;
  private destroyed: boolean = false;
  private readonly hotkeyCallback = (): void => {
    if (this.destroyed) {
      return;
    }
    if (!isDictationActive() && isTextInsertionTestActive()) {
      void executeTextInsertionTest().catch((error: Error) => {
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s text insertion test failed: %{public}s',
          BUILD_LABEL, JSON.stringify(error));
      });
      return;
    }
    void this.toggleRecording();
  };

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onCreate', BUILD_LABEL);
    initializeTextInsertionTest();
    initializeDictation();
    audioCapture.initialize();
    refreshTextInjectionAuthorization();
    AppStorage.setOrCreate('clientTab', 4);
    AppStorage.setOrCreate('clientNotice', '');
    AppStorage.setOrCreate('hotkeyStatus', 'Registering Alt+Space…');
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
      if (menuCode === 'transcribe') { void this.toggleRecording(); return; }
      AppStorage.set('clientTab', 4);
      AppStorage.set('clientNotice', menuCode === 'translate' || menuCode === 'agent' ?
        'Translate and Agent are not available in this release.' : '');
      void this.showConfiguration('tray menu');
    });
    this.prepareOverlay();
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onNewWant', BUILD_LABEL);
    this.showConfiguration('application launch');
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
    if (this.hotkeyRegistered) {
      try {
        inputConsumer.off('hotkeyChange', GLOBAL_HOTKEY, this.hotkeyCallback);
        this.hotkeyRegistered = false;
        hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s Alt+Space hotkey unregistered', BUILD_LABEL);
      } catch (error) {
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s hotkey unregister failed: %{public}s',
          BUILD_LABEL, JSON.stringify(error));
      }
    }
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
      const occupied = systemHotkeys.some((hotkey) =>
        hotkey.finalKey === GLOBAL_HOTKEY.finalKey &&
        hotkey.preKeys.length === GLOBAL_HOTKEY.preKeys.length &&
        hotkey.preKeys.every((key, index) => key === GLOBAL_HOTKEY.preKeys[index])
      );
      if (occupied) {
        AppStorage.set('hotkeyStatus', 'Alt+Space conflicts with a system shortcut.');
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s Alt+Space is reserved by a system hotkey', BUILD_LABEL);
        return;
      }

      inputConsumer.on('hotkeyChange', GLOBAL_HOTKEY, this.hotkeyCallback);
      this.hotkeyRegistered = true;
      AppStorage.set('hotkeyStatus', 'Alt+Space registered');
      trayState.refresh(this.context);
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s Alt+Space hotkey registered', BUILD_LABEL);
    } catch (error) {
      const details = error as BusinessError;
      AppStorage.set('hotkeyStatus', 'Hotkey registration failed: ' + (details.message ?? String(error)));
      hilog.error(LOG_DOMAIN, LOG_TAG,
        '%{public}s Overlay/hotkey setup failed code=%{public}d message=%{public}s',
        BUILD_LABEL, details.code ?? -1, details.message ?? String(error));
    }
  }

  private async toggleRecording(): Promise<void> {
    if (this.destroyed) { return; }
    try {
      await requestDictation(this.context);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s dictation toggle failed: %{public}s',
        BUILD_LABEL, JSON.stringify(error));
    }
  }

}
