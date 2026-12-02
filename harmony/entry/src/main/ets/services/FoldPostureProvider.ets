import { display } from '@kit.ArkUI';

export enum DesktopPosture { Unknown, Flat, HalfFolded }

/** DEVICE_VERIFY: Confirm Pura X Max emits posture transitions on the inner display. */
export class FoldPostureProvider {
  watch(onChange: (posture: DesktopPosture) => void): () => void {
    const listener = (status: display.FoldStatus): void => onChange(desktopPosture(status));
    try {
      if (!display.isFoldable()) {
        onChange(DesktopPosture.Flat);
        return () => {};
      }
      listener(display.getFoldStatus());
      display.on('foldStatusChange', listener);
      return () => {
        try { display.off('foldStatusChange', listener); } catch { /* Window may already be gone. */ }
      };
    } catch {
      onChange(DesktopPosture.Unknown);
      return () => {};
    }
  }

}

function desktopPosture(status: display.FoldStatus): DesktopPosture {
  switch (status) {
    case display.FoldStatus.FOLD_STATUS_HALF_FOLDED:
      return DesktopPosture.HalfFolded;
    case display.FoldStatus.FOLD_STATUS_EXPANDED:
    case display.FoldStatus.FOLD_STATUS_FOLDED:
      return DesktopPosture.Flat;
    default:
      return DesktopPosture.Unknown;
  }
}

