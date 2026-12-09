import { AbilityConstant, contextConstant, UIAbility, Want } from '@kit.AbilityKit';
import { statusBarManager } from '@kit.DeskTopExtensionKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';
import { loadTrayIcons } from '../TrayIcons';
import { trayState } from '../TrayState';

const ENTRY_WANT: Want = {
  bundleName: 'dev.openvoice.pc',
  moduleName: 'entry',
  abilityName: 'EntryAbility'
};

export default class BootstrapAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s BootstrapAbility onCreate', BUILD_LABEL);
    this.openConfiguration().catch(async (error: Error) => {
      hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s bootstrap failed: %{public}s', BUILD_LABEL, JSON.stringify(error));
      try {
        await this.context.terminateSelf();
      } catch (cleanupError) {
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s bootstrap termination failed: %{public}s',
          BUILD_LABEL, JSON.stringify(cleanupError));
      }
    });
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s BootstrapAbility onDestroy', BUILD_LABEL);
  }

  private async openConfiguration(): Promise<void> {
    if (trayState.registered) {
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s tray already registered; restoring existing window', BUILD_LABEL);
      try {
        await this.context.startAbility(ENTRY_WANT);
        await this.context.terminateSelf();
      } catch (error) {
        throw new Error(`Unable to restore the existing configuration ability: ${JSON.stringify(error)}`);
      }
      return;
    }

    const item: statusBarManager.StatusBarItem = {
      icons: await loadTrayIcons(this.context),
      quickOperation: {
        title: 'OpenVoice',
        height: 1,
        abilityName: ''
      },
      hoverTips: 'OpenVoice',
      statusBarGroupMenu: [[{
        title: 'Settings',
        menuCode: 'settings',
        menuAction: { abilityName: 'EntryAbility', moduleName: 'entry', notifyOnly: true }
      }]]
    };

    await new Promise<void>((resolve, reject) => {
      statusBarManager.addToStatusBar(this.context, item, (error) => {
        if (error) {
          reject(error);
          return;
        }
        resolve();
      });
    });
    trayState.registered = true;
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s tray registered', BUILD_LABEL);

    try {
      await this.context.startAbility(ENTRY_WANT, {
        processMode: contextConstant.ProcessMode.ATTACH_TO_STATUS_BAR_ITEM,
        startupVisibility: contextConstant.StartupVisibility.STARTUP_SHOW
      });
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s configuration ability attached to tray process', BUILD_LABEL);
    } catch (error) {
      trayState.registered = false;
      try {
        statusBarManager.removeFromStatusBar(this.context);
      } catch (cleanupError) {
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s tray cleanup failed: %{public}s',
          BUILD_LABEL, JSON.stringify(cleanupError));
      }
      throw new Error(`Unable to attach the configuration ability to the tray: ${JSON.stringify(error)}`);
    }

    try {
      await this.context.terminateSelf();
    } catch (error) {
      throw new Error(`Unable to finish the bootstrap ability: ${JSON.stringify(error)}`);
    }
  }
}
