import { UIAbility } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.loadDesktop(windowStage);
  }

  private async loadDesktop(windowStage: window.WindowStage): Promise<void> {
    try {
      const mainWindow = await windowStage.getMainWindow();
      await mainWindow.setWindowLayoutFullScreen(true);
      await mainWindow.setWindowSystemBarEnable([]);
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

