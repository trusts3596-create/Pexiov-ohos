import { UIContext } from '@kit.ArkUI';

/** Safe wrappers over the official UIContext prompt/dialog APIs (replaces deprecated global APIs). */
export function safeToast(ctx: UIContext, message: string): void {
  try {
    ctx.getPromptAction().showToast({ message: message });
  } catch (e) {
  }
}

export function safeAlert(ctx: UIContext, options: AlertDialogParamWithButtons): void {
  try {
    ctx.showAlertDialog(options);
  } catch (e) {
  }
}

export function safeActionSheet(ctx: UIContext, options: ActionSheetOptions): void {
  try {
    ctx.showActionSheet(options);
  } catch (e) {
  }
}
