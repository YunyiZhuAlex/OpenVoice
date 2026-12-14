import { common, contextConstant, UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export async function openAgent(context: common.UIAbilityContext): Promise<void> {
  await context.startAbility({ bundleName: 'dev.openvoice.pc', moduleName: 'entry', abilityName: 'AgentAbility' },
    { processMode: contextConstant.ProcessMode.ATTACH_TO_STATUS_BAR_ITEM,
      startupVisibility: contextConstant.StartupVisibility.STARTUP_SHOW });
}

export default class AgentAbility extends UIAbility {
  onWindowStageCreate(stage: window.WindowStage): void {
    stage.on('windowStageEvent', (event) => {
      if (event === window.WindowStageEventType.ACTIVE || event === window.WindowStageEventType.INACTIVE) {
        AppStorage.setOrCreate('AgentFocused', event === window.WindowStageEventType.ACTIVE);
      }
    });
    stage.loadContent('pages/Agent');
  }

  onWindowStageDestroy(): void {
    AppStorage.setOrCreate('AgentFocused', false);
  }
}
