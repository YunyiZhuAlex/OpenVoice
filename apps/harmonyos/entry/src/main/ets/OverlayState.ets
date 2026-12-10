import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

let overlayWindow: window.Window | undefined;
let overlayContext: common.UIAbilityContext | undefined;
let transitioning: boolean = false;
let resolveReady: ((target: window.Window) => void) | undefined;
let rejectReady: ((reason: Error) => void) | undefined;

const ready = new Promise<window.Window>((resolve, reject) => {
  resolveReady = resolve;
  rejectReady = reject;
});

export function waitForOverlayWindow(): Promise<window.Window> {
  return overlayWindow ? Promise.resolve(overlayWindow) : ready;
}

export function setOverlayAbility(context: common.UIAbilityContext, target: window.Window): void {
  overlayContext = context;
  overlayWindow = target;
  resolveReady?.(target);
  resolveReady = undefined;
  rejectReady = undefined;
}

export function failOverlaySetup(reason: Error): void {
  rejectReady?.(reason);
  rejectReady = undefined;
  resolveReady = undefined;
}

export async function showOverlayWindow(): Promise<void> {
  await setOverlayVisible(true);
}

export async function hideOverlayWindow(): Promise<void> {
  await setOverlayVisible(false);
}

async function setOverlayVisible(visible: boolean): Promise<void> {
  if (!overlayWindow || !overlayContext) {
    throw new Error('Overlay ability is not ready');
  }
  if (transitioning) {
    return;
  }

  transitioning = true;
  try {
    if (overlayWindow.isWindowShowing() === visible) {
      return;
    }
    if (visible) {
      await overlayContext.showAbility();
    } else {
      await overlayContext.hideAbility();
    }
  } catch (error) {
    throw new Error(`Overlay visibility change failed: ${JSON.stringify(error)}`);
  } finally {
    transitioning = false;
  }
}

export function clearOverlayWindow(target: window.Window): void {
  if (overlayWindow === target) {
    overlayWindow = undefined;
    overlayContext = undefined;
  }
}
