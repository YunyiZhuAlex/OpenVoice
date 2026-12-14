import { common } from '@kit.AbilityKit';
import { statusBarManager } from '@kit.DeskTopExtensionKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { LOG_DOMAIN, LOG_TAG } from './BuildInfo';
import { hasTextInjectionAuthorization } from './TextInsertion';

export function trayMenus(): statusBarManager.StatusBarGroupMenu[] {
  const action: statusBarManager.StatusBarMenuAction = { abilityName: 'EntryAbility', moduleName: 'entry', notifyOnly: true };
  // A menu click can deliver a new Want even with notifyOnly. Keep it off the editor-facing configuration window.
  const transcribe: statusBarManager.StatusBarMenuAction = {
    abilityName: 'OverlayAbility', moduleName: 'entry', notifyOnly: true
  };
  const mode = AppStorage.get<string>('voiceMode');
  const phase = AppStorage.get<string>('dictationState') ?? 'idle';
  const host = AppStorage.get<string>('hostState') ?? 'preparing';
  const permissions = AppStorage.get<string>('microphonePermissionStatus') === 'granted' && hasTextInjectionAuthorization();
  return [
    [{ title: 'Host · ' + host, menuCode: 'host', menuAction: action },
      { title: permissions ? 'Permissions · granted' : 'Permissions · action required', menuCode: 'permissions', menuAction: action }],
    [{ title: phase === 'recording' && mode === 'transcribe' ? 'Stop Transcribe · Alt+Space' : 'Transcribe · Alt+Space', menuCode: 'transcribe', menuAction: transcribe },
      { title: (phase === 'recording' && mode === 'translate' ? 'Stop ' : '') + 'Translate · Alt+Shift+Space', menuCode: 'translate', menuAction: transcribe },
      { title: (phase === 'recording' && mode === 'agent' ? 'Stop ' : '') + 'Agent · Ctrl+Alt+Space', menuCode: 'agent', menuAction: transcribe }],
    [{ title: 'Translate Window', menuCode: 'translations', menuAction: transcribe },
      { title: 'Agent Window', menuCode: 'conversation', menuAction: transcribe },
      { title: 'Settings', menuCode: 'settings', menuAction: action }]
  ];
}

export class TrayState {
  registered: boolean = false;

  refresh(context: common.Context): void {
    if (!this.registered) { return; }
    try { statusBarManager.updateStatusBarMenu(context, trayMenus()); }
    catch (error) { hilog.error(LOG_DOMAIN, LOG_TAG, 'Tray update failed: %{public}s', String(error)); }
  }
}

export const trayState: TrayState = new TrayState();
