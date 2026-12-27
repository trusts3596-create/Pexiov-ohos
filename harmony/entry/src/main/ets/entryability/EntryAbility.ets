import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { hdsMaterial } from '@kit.UIDesignKit';
import uiMaterial from '@ohos.arkui.uiMaterial';
import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { WindowSafeArea } from '../common/WindowSafeArea';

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
      // 首帧前先发布统一顶部安全区契约（读取失败回退兜底值），一级/二级页顶栏统一只读该值。
      WindowSafeArea.publishFromWindow(mainWindow, display.getDefaultDisplaySync().densityPixels);
      mainWindow.setWindowLayoutFullScreen(true).catch((err: Error) => {
        hilog.warn(DOMAIN, 'testTag', 'Failed to set full screen layout: %{public}s', JSON.stringify(err));
      });
      // 对齐 PiliNara：全屏沉浸 + 透明状态栏/导航栏；不写窗口底色同色硬盖，由全屏页面容器背景延伸至状态栏后方。
      mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
      }).catch((err: Error) => {
        hilog.warn(DOMAIN, 'testTag', 'Failed to set transparent system bars: %{public}s', JSON.stringify(err));
      });
      this.trackBottomIndicator(mainWindow);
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
    // Re-resolve the theme when the app follows the system color mode (theme/storage persistence no longer
    // delays setWindowSystemBarProperties: ThemeModeController emit drives same-frame sync in Index).
    const systemDark: boolean = newConfig.colorMode !== ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    AppState.get().refreshSystemTheme(systemDark);
    // 系统语言变化同样重新解析多语言词条（跟随系统，不做应用内切换）。
    I18n.refresh();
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
}
