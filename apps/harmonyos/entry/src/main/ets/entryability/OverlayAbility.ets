import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';
import { BUILD_LABEL, LOG_DOMAIN, LOG_TAG } from '../BuildInfo';
import { clearOverlayWindow, failOverlaySetup, setOverlayAbility } from '../OverlayState';

const OVERLAY_WIDTH: number = 640;
const OVERLAY_HEIGHT: number = 180;
const OVERLAY_BOTTOM_MARGIN: number = 80;

export default class OverlayAbility extends UIAbility {
  private overlayWindow: window.Window | undefined;
  private stageDestroyed: boolean = false;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s OverlayAbility onCreate (hidden startup)', BUILD_LABEL);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.stageDestroyed = false;
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s OverlayAbility onWindowStageCreate', BUILD_LABEL);
    windowStage.loadContent('pages/OverlayPreview', (loadError) => {
      if (loadError.code) {
        const error = new Error(`Overlay content load failed: ${JSON.stringify(loadError)}`);
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s %{public}s', BUILD_LABEL, error.message);
        failOverlaySetup(error);
        return;
      }

      windowStage.getMainWindow().then(async (mainWindow) => {
        try {
          mainWindow.setWindowDecorVisible(false);
          mainWindow.setWindowTitleButtonVisible(false, false, false);
          mainWindow.setWindowBackgroundColor('#00000000');
          await mainWindow.resize(OVERLAY_WIDTH, OVERLAY_HEIGHT);
          const screen = display.getDefaultDisplaySync();
          const area = await screen.getAvailableArea();
          await mainWindow.moveWindowTo(
            Math.floor(area.left + (area.width - OVERLAY_WIDTH) / 2),
            Math.floor(area.top + area.height - OVERLAY_HEIGHT - OVERLAY_BOTTOM_MARGIN)
          );
          await mainWindow.setWindowTopmost(true);
          await mainWindow.setWindowFocusable(false);
          await mainWindow.setWindowTouchable(false);
          if (this.stageDestroyed) {
            return;
          }
          this.overlayWindow = mainWindow;
          setOverlayAbility(this.context, mainWindow);
          hilog.info(LOG_DOMAIN, LOG_TAG,
            '%{public}s overlay ready (bottom-centered, topmost, non-focusable, non-touchable)', BUILD_LABEL);
        } catch (error) {
          const setupError = new Error(`Overlay window setup failed: ${JSON.stringify(error)}`);
          hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s %{public}s', BUILD_LABEL, setupError.message);
          failOverlaySetup(setupError);
        }
      }).catch((error: Error) => {
        const setupError = new Error(`Overlay main window lookup failed: ${JSON.stringify(error)}`);
        hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s %{public}s', BUILD_LABEL, setupError.message);
        failOverlaySetup(setupError);
      });
    });
  }

  onWindowStageDestroy(): void {
    this.stageDestroyed = true;
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s OverlayAbility onWindowStageDestroy', BUILD_LABEL);
    if (this.overlayWindow) {
      clearOverlayWindow(this.overlayWindow);
      this.overlayWindow = undefined;
    }
  }

  onForeground(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s OverlayAbility onForeground', BUILD_LABEL);
  }

  onBackground(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s OverlayAbility onBackground', BUILD_LABEL);
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s OverlayAbility onDestroy', BUILD_LABEL);
  }
}
