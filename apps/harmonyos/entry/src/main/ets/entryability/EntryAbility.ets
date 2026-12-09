import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s onCreate', BUILD_LABEL);
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s onDestroy', BUILD_LABEL);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s onWindowStageCreate', BUILD_LABEL);

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s loadContent failed code=%{public}d', BUILD_LABEL, err.code);
        return;
      }
      hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s content loaded', BUILD_LABEL);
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
}
