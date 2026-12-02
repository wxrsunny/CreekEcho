import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';

export default class EntryAbility extends UIAbility {
  onWindowStageCreate(stage: window.WindowStage): void {
    const gameWindow = stage.getMainWindowSync();
    gameWindow.setPreferredOrientation(window.Orientation.LANDSCAPE).catch(() => {});
    gameWindow.setWindowSystemBarEnable([]).catch(() => {});
    stage.loadContent('pages/Index', (error) => {
      if (error.code) {
        hilog.error(0x0, 'CreekEcho', 'loadContent: %{public}s', error.message);
      }
    });
  }
}
