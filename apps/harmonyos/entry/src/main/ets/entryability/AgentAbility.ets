import { common, contextConstant, UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

let activeContext: common.UIAbilityContext | undefined;

export async function openAgent(context: common.UIAbilityContext): Promise<void> {
  if (activeContext) {
    await activeContext.showAbility();
    return;
  }
  await context.startAbility({ bundleName: 'dev.openvoice.pc', moduleName: 'entry', abilityName: 'AgentAbility' },
    { processMode: contextConstant.ProcessMode.ATTACH_TO_STATUS_BAR_ITEM,
      startupVisibility: contextConstant.StartupVisibility.STARTUP_SHOW });
}

export default class AgentAbility extends UIAbility {
  onWindowStageCreate(stage: window.WindowStage): void {
    activeContext = this.context;
    stage.on('windowStageEvent', (event) => {
      if (event === window.WindowStageEventType.ACTIVE || event === window.WindowStageEventType.INACTIVE) {
        AppStorage.setOrCreate('AgentFocused', event === window.WindowStageEventType.ACTIVE);
      }
    });
    stage.loadContent('pages/Agent');
  }

  onWindowStageDestroy(): void {
    if (activeContext !== this.context) { return; }
    activeContext = undefined;
    AppStorage.setOrCreate('AgentFocused', false);
  }
}
