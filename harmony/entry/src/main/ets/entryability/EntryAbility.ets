import { UIAbility } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  private mainWindow?: window.Window;
  private readonly resize = () => this.updateCutoutInset();
  private readonly avoidAreaChanged = (event: window.AvoidAreaOptions) => {
    if (event.type === window.AvoidAreaType.TYPE_CUTOUT) {
      this.updateCutoutInset();
    }
  };

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.loadDesktop(windowStage);
  }

  onWindowStageDestroy(): void {
    const mainWindow = this.mainWindow;
    this.mainWindow = undefined;
    try {
      mainWindow?.off('windowSizeChange', this.resize);
      mainWindow?.off('avoidAreaChange', this.avoidAreaChanged);
    } catch {
      hilog.warn(0, 'PuraDesk', 'Could not remove window listeners');
    }
  }

  private updateCutoutInset(): void {
    try {
      const mainWindow = this.mainWindow;
      if (!mainWindow) { return; }
      const area = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const height = mainWindow.getWindowProperties().windowRect.height;
      let inset = 0;
      for (const rect of [area.bottomRect, area.leftRect, area.rightRect]) {
        // A corner camera can be reported on either edge after rotating.
        if (rect.width > 0 && rect.height > 0 && rect.top + rect.height > height * 0.75) {
          inset = Math.max(inset, height - rect.top);
        }
      }
      AppStorage.setOrCreate('keyboardCutoutInsetPx', Math.min(inset, height / 4));
    } catch {
      AppStorage.setOrCreate('keyboardCutoutInsetPx', 0);
    }
  }

  private async loadDesktop(windowStage: window.WindowStage): Promise<void> {
    try {
      const mainWindow = await windowStage.getMainWindow();
      await mainWindow.setWindowLayoutFullScreen(true);
      await mainWindow.setWindowSystemBarEnable([]);
      this.mainWindow = mainWindow;
      this.updateCutoutInset();
      mainWindow.on('windowSizeChange', this.resize);
      mainWindow.on('avoidAreaChange', this.avoidAreaChanged);
      await mainWindow.setPreferredOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED);
    } catch {
      hilog.warn(0, 'PuraDesk', 'Immersive window setup failed');
    }
    try {
      await windowStage.loadContent('pages/Index');
    } catch {
      hilog.error(0, 'PuraDesk', 'Failed to load the desktop page');
    }
  }
}

