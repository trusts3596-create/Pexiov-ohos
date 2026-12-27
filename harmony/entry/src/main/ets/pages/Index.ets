import { common } from '@kit.AbilityKit';
import { display, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { vibrator } from '@kit.SensorServiceKit';
import { AppState } from '../common/AppState';
import { WindowSafeArea, TOP_INSET_FALLBACK_VP } from '../common/WindowSafeArea';
import { NavManager, routeIdentity } from '../common/NavManager';
import { DockMotion } from '../common/DockMotion';
import {
  Route,
  ROUTE_ACTOR,
  ROUTE_DETAIL,
  ROUTE_DOWNLOADS,
  ROUTE_LOGIN,
  ROUTE_NOVEL_READER,
  ROUTE_SETTINGS,
  ROUTE_VIEWER,
  ROUTE_FAVORITES,
  ROUTE_HISTORY,
} from '../common/Router';
import { HeroAnchor } from '../common/Hero';
import { Motion } from '../common/Motion';
import { AmbientLight } from '../common/AmbientLight';
import { GripCapabilityGuard } from '../infra/extensions/GripCapabilityGuard';
import { ThemeModeController, ThemeApplier, ThemeMode } from '../infra/theme/ThemeModeController';
import { Prefs } from '../common/Prefs';
import { normalizeDockBlurMode } from '../common/DockBlur';
import { DownloadManager } from '../services/DownloadManager';
import { AuthService } from '../services/AuthService';
import { GlassBackground, GRID_MAX_WIDTH, Theme } from '../components/Glass';
import { DockGlassCustom } from '../components/DockGlassCustom';
import { DockHdsNative } from '../components/DockHdsNative';
import { USE_HDS_DOCK } from '../common/DockSwitch';
import { I18n } from '../common/I18n';
import {
  Icon,
  ICON_FAVORITES,
  ICON_FAVORITES_FILL,
  ICON_PROFILE,
  ICON_PROFILE_FILL,
  ICON_RANKING,
  ICON_RANKING_FILL,
  ICON_RECOMMEND,
  ICON_RECOMMEND_FILL,
  ICON_SEARCH,
} from '../components/Icon';
import { RecommendPage } from './RecommendPage';
import { RankingPage } from './RankingPage';
import { SearchPage } from './SearchPage';
import { FavoritesPage } from './FavoritesPage';
import { HistoryPage } from './HistoryPage';
import { ProfilePage } from './ProfilePage';
import { DetailPage } from './DetailPage';
import { ViewerPage } from './ViewerPage';
import { ActorPage } from './ActorPage';
import { NovelReaderPage } from './NovelReaderPage';
import { DownloadsPage } from './DownloadsPage';
import { SettingsPage } from './SettingsPage';
import { LoginPage } from './LoginPage';

interface TabItem {
  id: number;
  icon: string;
  iconSelected: string;
  label: string;
}

// 主导航 4 槽位（星标已迁出至「我的」页独立入口，由 showMineFavorites 控制显隐）。
// label 为多语言 key（I18n.t 查表，缺译文回退简体中文），不在此处硬编码文案。
const TABS: TabItem[] = [
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND_FILL, label: 'tab_recommend' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING_FILL, label: 'tab_ranking' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: 'tab_search' },
  { id: 3, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: 'tab_profile' },
];

/** ThemeApplier 的命名实现：ThemeModeController 变更时回调宿主页面重绘系统栏（透明栏 + 前景色 + 窗口底色）。 */
class IndexSystemBarApplier implements ThemeApplier {
  private readonly redraw: () => void;

  constructor(redraw: () => void) {
    this.redraw = redraw;
  }

  apply(mode: ThemeMode, isDark: boolean): void {
    this.redraw();
  }
}

const TAB_SEARCH: number = 2;

/**
 * Pexiov HarmonyOS root page (ArkUI).
 *
 * Navigation model:
 * - Root content: five dock tabs kept mounted (lazy on first visit) in a visibility stack so
 *   tab state survives page pushes and tab switches; a floating frosted-glass Dock sits above
 *   the gesture indicator (bottom spacing = max(indicatorHeight - 8, 12)).
 * - Secondary pages are real `NavDestination`s pushed onto an ArkUI `NavPathStack` through the
 *   native `Navigation` component (native back gesture / transitions); the `routes` array mirrors
 *   the stack for back-priority logic and is kept in sync by the push `onPop` callback.
 * - System back priority: overlay -> keyboard -> NavDestination (route interceptors) ->
 *   search editing/results -> tab visit history -> system background.
 */
@Entry
@Component
struct Index {
  @StorageProp('themeTick') @Watch('onThemeTick') themeTick: number = 0;
  /** 语言变化 tick：与 themeTick 一样驱动文案重求值（仅 zh↔en 变化时递增，旋转不触发）。 */
  @StorageProp('localeTick') localeTick: number = 0;
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @State ready: boolean = false;
  @State initError: string = '';
  @State tab: number = 0;
  @State routes: Route[] = [];
  @State visitedTabs: number[] = [0];
  @State visibleTick: number = 0;
  @State keyboardShown: boolean = false;
  @State searchEditing: boolean = false;
  // 顶部安全区（vp）：仅只读壳层/窗口统一契约（含兜底），一级页与二级页顶栏共用，禁止单页覆写。
  @StorageProp('topInsetVp') topInset: number = TOP_INSET_FALLBACK_VP;
  // 窗口尺寸（vp）：仅用于宽屏容器内 maxWidth 居中兜底与网格列数，不再驱动侧栏形态。
  @State windowWidthVp: number = 0;
  @State windowHeightVp: number = 0;
  /** 完整窗口高度（vp，含状态栏）：根容器显式铺满并 ignoreLayoutSafeArea 到状态栏后方。 */
  @State rootHeightVp: number = 0;
  // 环境光档位（AmbientLight 发布）：0 弱光 / 1 正常 / 2 强光；NORMAL 档 scrim 与旧值一致。
  @StorageProp('ambientDock') @Watch('onAmbientDock') ambientDock: number = 1;
  private tabHistory: number[] = [];
  private context: common.UIAbilityContext | undefined = undefined;
  private mainWindow: window.Window | undefined = undefined;
  private navStack: NavPathStack = new NavPathStack();
  /** 导航防重入锁：由 NavDestination onShown/onHidden 复位并带超时兜底，期间点击排队不丢弃。 */
  private navBusy: boolean = false;
  private navBusyTimer: number = -1;
  private pendingRoute: Route | undefined = undefined;
  private fallbackTimer: number = -1;
  private heroActiveTimer: number = -1;
  /** hero 退场动画结束前延迟收尾 routes/visibleTick，避免退场帧触发主列表重建。 */
  private popFinalizeTimer: number = -1;

  async aboutToAppear(): Promise<void> {
    try {
      this.context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      try {
        this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
      } catch (e) {
      }
      this.setupKeyboardObserver();
      this.setupFoldObserver();
      // 系统栏样式统一由 ThemeModeController 驱动：三态切换/冷启动恢复/系统变更同帧刷新前景色与窗口底色。
      ThemeModeController.setApplier(new IndexSystemBarApplier(this.RedrawSystemBars));
      await AppState.get().init(this.context);
      const ambientOn = await Prefs.getBool('ambient_dock', true);
      AppStorage.setOrCreate('ambientDock', ambientOn ? 1 : 0);
      const blurMode = normalizeDockBlurMode(await Prefs.getString('dock_blur_mode', 'balanced'));
      AppStorage.setOrCreate('dockBlurMode', blurMode);
      const showMineFavorites = await Prefs.getBool('show_mine_favorites', true);
      AppStorage.setOrCreate('showMineFavorites', showMineFavorites ? 1 : 0);
      if (ambientOn) {
        AmbientLight.start();
      }
      // 智感握持：独立于光感材质开关，仅做辅助高亮（能力不支持时自动旁路）。
      GripCapabilityGuard.start();
      AppState.get().applyTheme();
      await DownloadManager.init(this.context);
      await AuthService.init();
      // Resume waiting download tasks persisted from a previous run.
      DownloadManager.run();
      this.ready = true;
    } catch (e) {
      this.initError = I18n.tf('index_init_failed', '初始化失败：%s', JSON.stringify(e));
      this.ready = true;
    }
  }

  aboutToDisappear(): void {
    AmbientLight.stop();
    GripCapabilityGuard.stop();
    if (this.mainWindow !== undefined) {
      try {
        this.mainWindow.off('avoidAreaChange');
      } catch (e) {
      }
      this.mainWindow = undefined;
    }
    try {
      display.off('foldStatusChange');
    } catch (e) {
    }
  }

  /** 重读系统避让区：顶栏安全区（挖孔/状态栏）与手势条高度同步（竖屏单态，无侧栏避让）。 */
  private syncInsets(): void {
    if (this.mainWindow === undefined) {
      return;
    }
    try {
      WindowSafeArea.publishFromWindow(this.mainWindow, display.getDefaultDisplaySync().densityPixels);
    } catch (e) {
    }
    try {
      const nav = this.mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      AppStorage.setOrCreate('bottomIndicatorHeight', this.getUIContext().px2vp(nav.bottomRect.height));
    } catch (e) {
    }
  }

  /** 折叠态变化：同步展开标记并重读手势指示条避让（窗口尺寸另由根容器 onAreaChange 同步）。 */
  private setupFoldObserver(): void {
    try {
      if (!display.isFoldable()) {
        return;
      }
      const publish = (status: display.FoldStatus): void => {
        AppStorage.setOrCreate('foldExpanded', status === display.FoldStatus.FOLD_STATUS_EXPANDED);
        if (this.mainWindow !== undefined) {
          try {
            const area = this.mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
            AppStorage.setOrCreate('bottomIndicatorHeight', this.getUIContext().px2vp(area.bottomRect.height));
          } catch (e) {
          }
        }
      };
      publish(display.getFoldStatus());
      display.on('foldStatusChange', publish);
    } catch (e) {
    }
  }

  /** Keep system bar foreground and window background in sync with the theme. */
  onThemeTick(): void {
    this.applySystemBarStyle();
  }

  /** 供 ThemeModeController 调用的系统栏重绘回调（绑定本页 applySystemBarStyle）。 */
  private RedrawSystemBars: () => void = (): void => {
    this.applySystemBarStyle();
  };

  private applySystemBarStyle(): void {
    if (this.mainWindow === undefined) {
      return;
    }
    const content = Theme.isLight() ? '#000000' : '#FFFFFF';
    // 真透明系统栏：状态栏/导航栏背景透明，由全屏页面容器自身背景延伸到状态栏后方；仅同步前景图标反色。
    try {
      this.mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: content,
        navigationBarContentColor: content,
      }).catch((err: Error) => {
      });
    } catch (e) {
    }
  }

  private setupKeyboardObserver(): void {
    if (this.context === undefined) {
      return;
    }
    try {
      window.getLastWindow(this.context).then((win: window.Window) => {
        this.mainWindow = win;
        this.applySystemBarStyle();
        try {
          const rect = win.getWindowProperties().windowRect;
          if (rect.height > 0) {
            this.rootHeightVp = this.getUIContext().px2vp(rect.height);
          }
        } catch (e) {
        }
        try {
          WindowSafeArea.publishFromWindow(win, display.getDefaultDisplaySync().densityPixels);
        } catch (e) {
        }
        try {
          const area = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD);
          const shown = area.bottomRect.height > 0;
          NavManager.setKeyboardVisible(shown);
          this.keyboardShown = shown;
        } catch (e) {
        }
        try {
          win.on('avoidAreaChange', (options: window.AvoidAreaOptions) => {
            if (options.type === window.AvoidAreaType.TYPE_KEYBOARD) {
              const shown = options.area.bottomRect.height > 0;
              NavManager.setKeyboardVisible(shown);
              this.keyboardShown = shown;
            } else if (options.type === window.AvoidAreaType.TYPE_SYSTEM) {
              WindowSafeArea.publishPx(options.area.topRect.height, display.getDefaultDisplaySync().densityPixels);
            }
          });
        } catch (e) {
        }
      }).catch((err: Error) => {
      });
    } catch (e) {
    }
  }

  // ---------- tab switching / dock slider ----------

  private switchTab(id: number): void {
    if (id === this.tab) {
      return;
    }
    if (id < 0 || id >= TABS.length) {
      return;
    }
    const hist = this.tabHistory.filter((t: number) => t !== id);
    hist.push(this.tab);
    this.tabHistory = hist.slice(-8);
    if (this.visitedTabs.indexOf(id) < 0) {
      this.visitedTabs = this.visitedTabs.concat([id]);
    }
    this.tab = id;
    this.visibleTick++;
    DockMotion.revealDock();
  }

  private hapticLight(): void {
    try {
      vibrator.startVibration({ type: 'preset', effectId: 'ohos.vibrator.preset.impact', count: 1 }, { id: 0, usage: 'touch' }).catch((err: Error) => {
      });
    } catch (e) {
    }
  }

  private onAmbientDock(): void {
    if (this.ambientDock === 0) {
      AmbientLight.stop();
      AppStorage.setOrCreate('ambientLevel', 1);
      AppStorage.setOrCreate('ambientBlend', 0.5);
    } else {
      AmbientLight.start();
    }
  }

  // ---------- navigation (ArkUI Navigation + NavPathStack) ----------

  private beginNavLock(ms: number = 450): void {
    this.navBusy = true;
    if (this.navBusyTimer >= 0) {
      clearTimeout(this.navBusyTimer);
    }
    this.navBusyTimer = setTimeout(() => {
      this.navBusyTimer = -1;
      this.navBusy = false;
      this.flushPendingRoute();
    }, ms);
  }

  private endNavLock(): void {
    if (this.navBusyTimer >= 0) {
      clearTimeout(this.navBusyTimer);
      this.navBusyTimer = -1;
    }
    this.navBusy = false;
    this.flushPendingRoute();
  }

  private flushPendingRoute(): void {
    const next = this.pendingRoute;
    if (next !== undefined) {
      this.pendingRoute = undefined;
      this.open(next);
    }
  }

  private topStackName(): string {
    const names = this.navStack.getAllPathName();
    return names.length > 0 ? names[names.length - 1] : '';
  }

  /**
   * 用真实 NavPathStack 校正 routes 镜像：系统返回/标题栏返回时 push 的 onPop 回调可能滞后或未触发，
   * 残留同名路由会导致 open() 去重误拦（首次点击设置/星标被静默吞掉）。
   */
  private reconcileRoutesMirror(): void {
    const names = this.navStack.getAllPathName();
    if (names.length === this.routes.length) {
      return;
    }
    if (names.length < this.routes.length) {
      // 系统/标题栏返回后镜像残留未弹出的条目：按真实栈深度截断并核对页面名。
      const next: Route[] = [];
      for (let i = 0; i < names.length; i++) {
        if (i < this.routes.length && this.routes[i].name === names[i]) {
          next.push(this.routes[i]);
        }
      }
      const hadOpen = this.routes.length > 0;
      this.routes = next.length === names.length ? next : this.routes.slice(0, names.length);
      if (hadOpen && this.routes.length === 0) {
        this.visibleTick++;
      }
      if (this.routes.length === 0 && this.popFinalizeTimer >= 0) {
        clearTimeout(this.popFinalizeTimer);
        this.popFinalizeTimer = -1;
      }
    }
  }

  private open(route: Route): void {
    // 上一次 hero 退场收尾尚未执行完就再次打开：先同步收尾，避免定时器误删新入栈路由。
    this.flushPendingPop();
    this.reconcileRoutesMirror();
    const top = this.routes.length > 0 ? this.routes[this.routes.length - 1] : undefined;
    if (top !== undefined && routeIdentity(top) === routeIdentity(route)) {
      return;
    }
    // 简单页（设置/下载/登录）同名已在真实 NavPathStack 栈顶时跳过重复入栈，
    // 镜像 routes 滞后也不会误拦或重复 push。
    if (routeIdentity(route) === route.name && this.topStackName() === route.name) {
      return;
    }
    if (this.navBusy) {
      // 转场进行中：排队最近一次点击，锁释放后自动执行，不静默丢弃。
      this.pendingRoute = route;
      return;
    }
    this.beginNavLock();
    this.routes = this.routes.concat([route]);
    try {
      this.navStack.pushPathByName(route.name, route, (info: PopInfo) => {
        this.onRoutePopped();
      });
    } catch (e) {
      // 入栈异常：回滚镜像并释放锁，允许用户重新点击。
      this.onRoutePopped();
      this.endNavLock();
    }
  }

  private onRoutePopped(): void {
    if (this.routes.length === 0) {
      this.endNavLock();
      return;
    }
    const popped = this.routes[this.routes.length - 1];
    if (popped.heroId.length > 0) {
      // 详情/看图走原生 pop 动画：镜像与 visibleTick 延后到退场结束再更新，
      // 防止退场帧里 activeTick 变化触发推荐/我的页整项重绘。
      if (this.popFinalizeTimer >= 0) {
        return;
      }
      this.popFinalizeTimer = setTimeout(() => {
        this.popFinalizeTimer = -1;
        this.finalizeRoutePop();
      }, Motion.HERO_EXIT_MS + 20);
      this.endNavLock();
      return;
    }
    this.finalizeRoutePop();
  }

  private finalizeRoutePop(): void {
    if (this.routes.length === 0) {
      return;
    }
    this.routes = this.routes.slice(0, this.routes.length - 1);
    if (this.routes.length === 0) {
      this.visibleTick++;
    }
    this.endNavLock();
  }

  private flushPendingPop(): void {
    if (this.popFinalizeTimer >= 0) {
      clearTimeout(this.popFinalizeTimer);
      this.popFinalizeTimer = -1;
      this.finalizeRoutePop();
    }
  }

  private popRoute(): boolean {
    if (this.popFinalizeTimer >= 0 || this.fallbackTimer >= 0) {
      return true;
    }
    this.reconcileRoutesMirror();
    if (this.routes.length === 0) {
      return false;
    }
    const top = this.routes[this.routes.length - 1];
    if (this.isHeroNav(top) && !this.heroAnchorUsable(top)) {
      this.fallbackPop();
      return true;
    }
    // 统一原生退场，不再触发全局 heroActive/几何飞回。
    this.beginNavLock();
    if (this.navStack.size() > 0) {
      this.navStack.pop();
    } else {
      this.onRoutePopped();
    }
    return true;
  }
  private flashHeroActive(ms: number): void {
    AppStorage.setOrCreate('heroActive', 1);
    if (this.heroActiveTimer >= 0) {
      clearTimeout(this.heroActiveTimer);
    }
    this.heroActiveTimer = setTimeout(() => {
      this.heroActiveTimer = -1;
      AppStorage.setOrCreate('heroActive', 0);
    }, ms);
  }

  /** 共享元素飞回动画已移除（主图会飞脱叠压按钮）；详情/看图统一走原生 NavDestination 转场。 */
  private isHeroNav(route: Route): boolean {
    return false;
  }

  /** 返回时锚点可用性：详情看来源卡片（在树且在视口），看图看详情封面。 */
  private heroAnchorUsable(route: Route): boolean {
    if (route.name === ROUTE_DETAIL) {
      return HeroAnchor.sourceUsable(route.heroId);
    }
    return HeroAnchor.coverAlive(route.heroId);
  }

  /** 锚点不可用时的原地淡出/微缩放退场：先断开 geometryTransition 绑定再动画，避免两套退场叠加。 */
  private fallbackPop(): void {
    if (this.fallbackTimer >= 0) {
      return;
    }
    // 空串 id 会清除 geometryTransition 绑定（SDK d.ts 明确语义），本次不再走共享元素飞出。
    AppStorage.setOrCreate('heroFallback', 1);
    AppStorage.setOrCreate('heroExitDim', 0);
    this.fallbackTimer = setTimeout(() => {
      this.fallbackTimer = -1;
      if (this.navStack.size() > 0) {
        this.navStack.pop();
      } else {
        this.onRoutePopped();
      }
      AppStorage.setOrCreate('heroExitDim', 1);
      AppStorage.setOrCreate('heroActive', 0);
      // 等节点真正移除后再恢复绑定，确保退场全程无 geometryTransition。
      setTimeout(() => {
        AppStorage.setOrCreate('heroFallback', 0);
      }, 80);
    }, Motion.FALLBACK_OUT_MS + 10);
  }

  private back(): void {
    this.popRoute();
  }

  /** System back (gesture / key) handler for the root entry page. */
  onBackPress(): boolean {
    if (!this.ready) {
      return true;
    }
    // 1. Top-most overlay / popup / sheet.
    if (NavManager.closeTopOverlay()) {
      return true;
    }
    // 2. Soft keyboard visible: dismiss it first (and drop search edit state if on the search tab).
    if (NavManager.isKeyboardVisible()) {
      NavManager.hideKeyboard();
      if (this.routes.length === 0 && this.tab === TAB_SEARCH) {
        NavManager.runInterceptor('tab:search');
      }
      return true;
    }
    // 3. Secondary pages: route interceptors, then pop.
    this.reconcileRoutesMirror();
    if (this.routes.length > 0) {
      const top = this.routes[this.routes.length - 1];
      if (NavManager.runInterceptor('route:' + routeIdentity(top))) {
        return true;
      }
      this.popRoute();
      return true;
    }
    // 4. Search editing -> exit edit; search results sub-page -> search main.
    if (this.tab === TAB_SEARCH && NavManager.runInterceptor('tab:search')) {
      return true;
    }
    // 5. Primary tabs: walk the actual tab visit history.
    if (this.tabHistory.length > 0) {
      const prev = this.tabHistory[this.tabHistory.length - 1];
      this.tabHistory = this.tabHistory.slice(0, this.tabHistory.length - 1);
      this.tab = prev;
      this.visibleTick++;
      DockMotion.revealDock();
      return true;
    }
    // 6. Root page: let the system handle it (moves the task to background).
    return false;
  }

  private activeTickFor(tabId: number): number {
    return this.tab === tabId && this.routes.length === 0 ? this.visibleTick : 0;
  }

  private routeOf(param: object): Route {
    return param as Route;
  }

  /** 二级页原生标题栏：全部走多语言词条（缺译文回退简体中文原文）。 */
  private titleFor(name: string): string {
    if (name === ROUTE_SETTINGS) {
      return I18n.t('route_settings', '设置');
    }
    if (name === ROUTE_FAVORITES) {
      return I18n.t('route_favorites', '星标');
    }
    if (name === ROUTE_HISTORY) {
      return I18n.t('route_history', '浏览历史');
    }
    if (name === ROUTE_DETAIL) {
      return I18n.t('route_detail', '作品详情');
    }
    if (name === ROUTE_VIEWER) {
      return I18n.t('route_viewer', '看图');
    }
    if (name === ROUTE_ACTOR) {
      return I18n.t('route_actor', '画师主页');
    }
    if (name === ROUTE_NOVEL_READER) {
      return I18n.t('route_novel_reader', '小说阅读');
    }
    if (name === ROUTE_DOWNLOADS) {
      return I18n.t('route_downloads', '下载队列');
    }
    if (name === ROUTE_LOGIN) {
      return I18n.t('route_login', '登录 pixiv');
    }
    return '';
  }

  @Builder
  destinationBuilder(name: string, param: object) {
    NavDestination() {
      Column() {
        this.routeView(this.routeOf(param))
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Theme.bgPrimary)
    }
    .mode(NavDestinationMode.STANDARD)
    .hideTitleBar(false)
    .title(this.titleFor(name), {
      backgroundColor: Theme.bgPrimary,
      backgroundBlurStyle: BlurStyle.NONE,
    })
    .backgroundColor(Theme.bgPrimary)
    // Navigation 全屏后由自带顶部安全区 padding 避让状态栏；背景随整个 NavDestination 一起参与转场。
    .padding({ top: this.topInset })
    // 所有二级页统一使用原生 NavDestination 进退场，不再绑定 geometryTransition 共享元素。
    .systemTransition(NavigationSystemTransitionType.DEFAULT)
    .onShown(() => {
      // 进场完成：统一复位导航锁并执行排队点击（含被系统打断的转场）。
      this.endNavLock();
      this.reconcileRoutesMirror();
    })
    .onHidden(() => {
      // 退场/被覆盖：同样复位锁，避免锁悬空吞掉后续点击。
      this.endNavLock();
      // 系统返回/标题栏返回时 push 的 onPop 回调可能滞后或未触发：用真实 NavPathStack 校正 routes 镜像，
      // 否则 routes.length 残留会让被隐藏的一级页壳层无法恢复。
      this.reconcileRoutesMirror();
      setTimeout(() => {
        this.reconcileRoutesMirror();
      }, 120);
      setTimeout(() => {
        this.reconcileRoutesMirror();
      }, 360);
    })
    .onBackPressed(() => {
      if (NavManager.closeTopOverlay()) {
        return true;
      }
      if (NavManager.isKeyboardVisible()) {
        NavManager.hideKeyboard();
        return true;
      }
      const backRoute = this.routeOf(param);
      if (this.fallbackTimer >= 0 || this.popFinalizeTimer >= 0) {
        return true;
      }
      if (this.isHeroNav(backRoute) && !this.heroAnchorUsable(backRoute)) {
        this.fallbackPop();
        return true;
      }
      if (NavManager.runInterceptor('route:' + routeIdentity(this.routeOf(param)))) {
        return true;
      }
      return false;
    })
  }

  @Builder
  routeView(route: Route) {
    if (route.name === ROUTE_DETAIL) {
      DetailPage({
        seed: route.illust,
        heroId: route.heroId,
        onOpen: (r: Route) => {
          this.open(r);
        },
        onBack: () => {
          this.back();
        },
      })
    } else if (route.name === ROUTE_VIEWER) {
      ViewerPage({
        illust: route.illust,
        heroId: route.heroId,
        onBack: () => {
          this.back();
        },
      })
    } else if (route.name === ROUTE_ACTOR) {
      ActorPage({
        userId: route.userId,
        onOpen: (r: Route) => {
          this.open(r);
        },
        onBack: () => {
          this.back();
        },
      })
    } else if (route.name === ROUTE_NOVEL_READER) {
      NovelReaderPage({
        seed: route.novel,
        onBack: () => {
          this.back();
        },
      })
    } else if (route.name === ROUTE_FAVORITES) {
      FavoritesPage({
        onOpen: (r: Route) => {
          this.open(r);
        },
        asRoute: true,
      })
    } else if (route.name === ROUTE_HISTORY) {
      HistoryPage({
        onOpen: (r: Route) => {
          this.open(r);
        },
      })
    } else if (route.name === ROUTE_SETTINGS) {
      SettingsPage({
        onOpen: (r: Route) => {
          this.open(r);
        },
        onBack: () => {
          this.back();
        },
      })
    } else if (route.name === ROUTE_LOGIN) {
      LoginPage({
        onBack: () => {
          this.back();
        },
      })
    } else if (route.name === ROUTE_DOWNLOADS) {
      DownloadsPage({
        onBack: () => {
          this.back();
        },
      })
    } else {
      Column({ space: 10 }) {
        Text(I18n.t('common_unknown_page', '未知页面')).fontSize(14).fontColor(Theme.textSecondary)
        Button(I18n.t('common_back', '返回')).onClick(() => this.back())
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor(Theme.bgPrimary)
    }
  }

  @Builder
  tabContent() {
    Stack() {
      if (this.visitedTabs.indexOf(0) >= 0) {
        Column() {
          RecommendPage({
            onOpen: (r: Route) => {
              this.open(r);
            },
            activeTick: this.activeTickFor(0),
          })
        }
        .width('100%')
        .height('100%')
        .visibility(this.tab === 0 ? Visibility.Visible : Visibility.Hidden)
        .hitTestBehavior(this.tab === 0 ? HitTestMode.Default : HitTestMode.None)
      }
      if (this.visitedTabs.indexOf(1) >= 0) {
        Column() {
          RankingPage({
            onOpen: (r: Route) => {
              this.open(r);
            },
          })
        }
        .width('100%')
        .height('100%')
        .visibility(this.tab === 1 ? Visibility.Visible : Visibility.Hidden)
        .hitTestBehavior(this.tab === 1 ? HitTestMode.Default : HitTestMode.None)
      }
      if (this.visitedTabs.indexOf(2) >= 0) {
        Column() {
          SearchPage({
            onOpen: (r: Route) => {
              this.open(r);
            },
            onEditingChange: (editing: boolean) => {
              this.searchEditing = editing;
            },
          })
        }
        .width('100%')
        .height('100%')
        .visibility(this.tab === 2 ? Visibility.Visible : Visibility.Hidden)
        .hitTestBehavior(this.tab === 2 ? HitTestMode.Default : HitTestMode.None)
      }
      if (this.visitedTabs.indexOf(3) >= 0) {
        Column() {
          ProfilePage({
            onOpen: (r: Route) => {
              this.open(r);
            },
            activeTick: this.activeTickFor(3),
          })
        }
        .width('100%')
        .height('100%')
        .visibility(this.tab === 3 ? Visibility.Visible : Visibility.Hidden)
        .hitTestBehavior(this.tab === 3 ? HitTestMode.Default : HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Stack() {
      // themeTick / localeTick 任一变化时重挂文案层（localeTick 只在语言真变时递增，旋转不触发）。
      ForEach([this.themeTick * 1000 + this.localeTick], (tick: number) => {
        Stack() {
          GlassBackground()
          if (!this.ready) {
            Column({ space: 12 }) {
              LoadingProgress().width(34).height(34).color(Theme.accent)
              Text(I18n.t('app_initializing', '正在初始化 Pexiov…')).fontSize(13).fontColor(Theme.textSecondary)
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
          } else {
            Navigation(this.navStack) {
              Stack({ alignContent: Alignment.Bottom }) {
                if (USE_HDS_DOCK) {
                  // 官方 HdsTabs 轨道：整页延伸到状态栏后方，各页顶栏内容只读 topInset 契约避让。
                  Column() {
                    DockHdsNative({
                      activeTab: this.tab,
                      onSelect: (id: number) => {
                        this.switchTab(id);
                      },
                      onOpen: (r: Route) => {
                        this.open(r);
                      },
                      onEditingChange: (editing: boolean) => {
                        this.searchEditing = editing;
                      },
                      activeTickFor: (tab: number) => {
                        return this.activeTickFor(tab);
                      },
                    })
                  }
                  .width('100%')
                  .height('100%')
                } else {
                  // 竖屏单态（无侧栏）：单一固定 Stack 根，主内容常驻，Dock 作为底部兄弟层。
                  Stack({ alignContent: Alignment.Top }) {
                    Column() {
                      if (this.initError.length > 0) {
                        Text(this.initError).fontSize(11).fontColor(Theme.danger).padding(6)
                      }
                      Column() {
                        this.tabContent()
                      }
                      .layoutWeight(1)
                      .width('100%')
                    }
                    .width('100%')
                    .height('100%')
                    // 宽屏容器（折叠展开/平板）仅为防贴边撕裂：外层 maxWidth 居中兜底，不维护独立横屏排版。
                    .constraintSize({ maxWidth: GRID_MAX_WIDTH })
                  }
                  .width('100%')
                  .height('100%')
                  .zIndex(1)
                }

                if (!USE_HDS_DOCK && !this.searchEditing && !this.keyboardShown) {
                  DockGlassCustom({
                    activeTab: this.tab,
                    onSelect: (id: number) => {
                      this.switchTab(id);
                    },
                  })
                    .zIndex(20)
                }
              }
              .width('100%')
              .height('100%')
              // 二级页转场期间隐藏一级页壳层（含 Dock），只保留统一壳底色，消除旧页胶囊/卡片侧边残影。
              .visibility(this.routes.length > 0 ? Visibility.Hidden : Visibility.Visible)
              .hitTestBehavior(this.routes.length > 0 ? HitTestMode.None : HitTestMode.Default)
              .onAreaChange((oldValue: Area, newValue: Area) => {
                const w = Number(newValue.width);
                const h = Number(newValue.height);
                this.windowWidthVp = w;
                this.windowHeightVp = h;
                AppStorage.setOrCreate('windowWidthVp', w);
                AppStorage.setOrCreate('windowHeightVp', h);
                // 仅首次测量/尺寸为 0 时复位 Dock 瞬态并重读安全区；竖屏单态无侧栏切换逻辑。
                if (oldValue.width === undefined || Number(oldValue.width) === 0) {
                  DockMotion.resetDockVisibility();
                  this.syncInsets();
                }
              })
            }
            .mode(NavigationMode.Stack)
            .hideTitleBar(true)
            .navDestination(this.destinationBuilder)
            .backgroundColor(Theme.bgPage)
            .width('100%')
            .height('100%')
          }
        }
        .width('100%')
        .height('100%')
      }, (tick: number) => 'theme_' + tick)
    }
    .width('100%')
    .height(this.rootHeightVp > 0 ? this.rootHeightVp : '100%')
    // 对齐 PiliNara：根容器按完整窗口高度 + ignoreLayoutSafeArea(TOP) 真正延伸到状态栏后方（非窗口底色同色硬盖），
    // 状态栏/导航栏保持透明；一级页内容与二级页标题栏由壳层 topInset padding 严格避让。
    .backgroundColor(Theme.bgPage)
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
  }
}
