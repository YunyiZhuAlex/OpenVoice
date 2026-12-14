import { common, contextConstant, UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export function openTranslate(context: common.UIAbilityContext): Promise<void> {
  return context.startAbility({ bundleName: 'dev.openvoice.pc', moduleName: 'entry', abilityName: 'TranslateAbility' },
    { processMode: contextConstant.ProcessMode.ATTACH_TO_STATUS_BAR_ITEM });
}

export default class TranslateAbility extends UIAbility {
  onWindowStageCreate(stage: window.WindowStage): void {
    stage.on('windowStageEvent', (event) => {
      if (event === window.WindowStageEventType.ACTIVE || event === window.WindowStageEventType.INACTIVE) {
        AppStorage.setOrCreate('TranslateFocused', event === window.WindowStageEventType.ACTIVE);
      }
    });
    stage.loadContent('pages/Translate');
  }

  onWindowStageDestroy(): void {
    AppStorage.setOrCreate('TranslateFocused', false);
  }
}
