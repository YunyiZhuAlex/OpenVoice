import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { statusBarManager } from '@kit.DeskTopExtensionKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';
import { trayState } from '../TrayState';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onCreate', BUILD_LABEL);
    statusBarManager.on('statusBarIconClick', () => {
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s tray icon clicked', BUILD_LABEL);
      this.showConfiguration('tray icon');
    });
    statusBarManager.on('rightMenuClick', (event) => {
      const menuCode = event.data?.['menuCode'] as string | undefined;
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s tray menu clicked: %{public}s', BUILD_LABEL, String(menuCode));
      if (menuCode === 'settings') {
        this.showConfiguration('Settings menu');
      }
    });
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onNewWant', BUILD_LABEL);
    this.showConfiguration('application launch');
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s EntryAbility onDestroy', BUILD_LABEL);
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

}
