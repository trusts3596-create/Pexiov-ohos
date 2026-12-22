import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { hdsMaterial } from '@kit.UIDesignKit';
import uiMaterial from '@ohos.arkui.uiMaterial';
import { AppState } from '../common/AppState';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | undefined = undefined;

  /** 排查算力档位与光感能力：记录系统沉浸材质支持、全局材质等级、应用材质配置、HDS 支持类型。 */
  private logMaterialProbe(): void {
    try {
      const info = uiMaterial.getMaterialInfo();
      hilog.info(DOMAIN, 'testTag',
        'materialProbe immersive=%{public}s level=%{public}d state=%{public}d type=%{public}d hdsTypes=%{public}s osApi=%{public}d',
        String(uiMaterial.isImmersiveMaterialSupported()), uiMaterial.getGlobalMaterialLevel(), info.state, info.type,
        JSON.stringify(hdsMaterial.getSystemMaterialTypes()), deviceInfo.distributionOSApiVersion);
    } catch (e) {
      hilog.error(DOMAIN, 'testTag', 'materialProbe failed: %{public}s', JSON.stringify(e));
    }
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    this.logMaterialProbe();
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');
    try {
      // Immersive layout: window content extends behind the status bar and the bottom gesture
      // navigation area, so the app gradient can paint there instead of the system's black band.
      // ArkUI's safe-area machinery keeps interactive content (and the dock) clear of the system bars.
      const mainWindow = windowStage.getMainWindowSync();
      this.mainWindow = mainWindow;
      mainWindow.setWindowLayoutFullScreen(true).catch((err: Error) => {
        hilog.warn(DOMAIN, 'testTag', 'Failed to set full screen layout: %{public}s', JSON.stringify(err));
      });
      this.trackBottomIndicator(mainWindow);
      this.trackLandscapeIndicator(mainWindow);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to get main window. Cause: %{public}s', JSON.stringify(err));
    }

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    // Re-resolve the theme when the app follows the system color mode, then sync the status bar
    // content color so it stays legible against the official sys.color background.
    AppState.get().refreshSystemTheme();
    this.applyStatusBarContentColor(AppState.get().isEffectiveLight());
  }

  private applyStatusBarContentColor(light: boolean): void {
    if (this.mainWindow === undefined) {
      return;
    }
    const content = light ? '#000000' : '#FFFFFF';
    this.mainWindow.setWindowSystemBarProperties({
      statusBarContentColor: content,
      navigationBarContentColor: content,
      statusBarColor: '#00000000',
      navigationBarColor: '#00000000',
    }).catch((err: Error) => {
    });
  }

  /** Publishes the gesture-navigation-indicator height (vp) to AppStorage for the floating Dock. */
  private trackBottomIndicator(win: window.Window): void {
    try {
      const density = display.getDefaultDisplaySync().densityPixels;
      const toVp = (px: number): number => {
        return density > 0 ? Math.round(px / density) : px;
      };
      const update = (px: number): void => {
        AppStorage.setOrCreate('bottomIndicatorHeight', toVp(px));
      };
      update(win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR).bottomRect.height);
      win.on('avoidAreaChange', (options: window.AvoidAreaOptions) => {
        if (options.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
          update(options.area.bottomRect.height);
        }
      });
    } catch (err) {
      hilog.warn(DOMAIN, 'testTag', 'Failed to track navigation indicator: %{public}s', JSON.stringify(err));
    }
  }

  /**
   * 横屏（>=600vp）隐藏系统手势指示条（页面最底缘那条浅色残条是系统导航指示条，不是 Dock 占位），
   * 竖屏恢复显示；只用官方 setSpecificSystemBarEnabled，失败仅记录日志不影响界面。
   */
  private trackLandscapeIndicator(win: window.Window): void {
    try {
      const density = display.getDefaultDisplaySync().densityPixels;
      const apply = (widthPx: number): void => {
        const landscape = density > 0 ? widthPx / density >= 600 : widthPx >= 600;
        win.setSpecificSystemBarEnabled('navigationIndicator', !landscape).catch((err: Error) => {
          hilog.warn(DOMAIN, 'testTag', 'navigationIndicator toggle failed: %{public}s', JSON.stringify(err));
        });
      };
      apply(win.getWindowProperties().windowRect.width);
      win.on('windowSizeChange', (size: window.Size) => {
        apply(size.width);
      });
    } catch (err) {
      hilog.warn(DOMAIN, 'testTag', 'Failed to track landscape indicator: %{public}s', JSON.stringify(err));
    }
  }
}
