import { common } from '@kit.AbilityKit';
import { curves, display, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { vibrator } from '@kit.SensorServiceKit';
import { Radius } from '../common/Radius';
import { AppState } from '../common/AppState';
import { NavManager, routeIdentity } from '../common/NavManager';
import { DockMotion } from '../common/DockMotion';
import {
  Route,
  ROUTE_ACTOR,
  ROUTE_DETAIL,
  ROUTE_DOWNLOADS,
  ROUTE_HIDDEN,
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
import { Prefs } from '../common/Prefs';
import { normalizeDockBlurMode } from '../common/DockBlur';
import { DownloadManager } from '../services/DownloadManager';
import { AuthService } from '../services/AuthService';
import { GlassBackground, Theme } from '../components/Glass';
import { DockGlassCustom } from '../components/DockGlassCustom';
import { DockHdsNative } from '../components/DockHdsNative';
import { USE_HDS_DOCK } from '../common/DockSwitch';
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
import { HiddenMediaHome, HiddenMediaStore } from 'hidden_media';

interface TabItem {
  id: number;
  icon: string;
  iconSelected: string;
  label: string;
}

// 主导航 4 槽位（星标已迁出至「我的」页独立入口，由 showMineFavorites 控制显隐）。
const TABS: TabItem[] = [
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND_FILL, label: '推荐' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING_FILL, label: '排行' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: '搜索' },
  { id: 3, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: '我的' },
];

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
 * - System back priority: overlay -> keyboard -> NavDestination (hidden sub-pages, route
 *   interceptors) -> search editing/results -> tab visit history -> system background.
 */
@Entry
@Component
struct Index {
  @StorageProp('themeTick') @Watch('onThemeTick') themeTick: number = 0;
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @State ready: boolean = false;
  @State initError: string = '';
  @State tab: number = 0;
  @State routes: Route[] = [];
  @State visitedTabs: number[] = [0];
  @State visibleTick: number = 0;
  @State keyboardShown: boolean = false;
  @State searchEditing: boolean = false;
  // Status-bar inset (vp) while in immersive full-screen layout.
  @State topInset: number = 0;
  // 横屏/宽屏侧栏形态：窗口尺寸与左侧挖孔/安全区避让（vp）。
  @State windowWidthVp: number = 0;
  @State windowHeightVp: number = 0;
  @State leftInset: number = 0;
  // Side Rail / Dock 形态跟踪：跨断点翻转时复位 Dock 瞬态，防滑块/模糊残留。
  // Side Rail 滑动指示块纵向偏移（52 项高 + 6 间距逐项步进，动画与 Dock 滑块同档 Motion.TAB_SLIDER_MS）。
  @State railY: number = 0;
  @State railHover: number = -1;
  private railDragging: boolean = false;
  private railStartY: number = 0;
  private railLastVelocityY: number = 0;
  // 环境光档位（AmbientLight 发布）：0 弱光 / 1 正常 / 2 强光；NORMAL 档 scrim 与旧值一致。
  @StorageProp('ambientDock') @Watch('onAmbientDock') ambientDock: number = 1;
  private topInsetPx: number = 0;
  private tabHistory: number[] = [];
  private hiddenBackHandler: (() => boolean) | undefined = undefined;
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
      AppState.get().applyTheme();
      await DownloadManager.init(this.context);
      await HiddenMediaStore.get().init(this.context);
      await AuthService.init();
      // Resume waiting download tasks persisted from a previous run.
      DownloadManager.run();
      this.ready = true;
    } catch (e) {
      this.initError = '初始化失败：' + JSON.stringify(e);
      this.ready = true;
    }
  }

  aboutToDisappear(): void {
    AmbientLight.stop();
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

  /** 横屏 / 宽屏 / 折叠展开断点（600vp）：隐藏底部 Dock，切换左侧窄边 Side Rail。 */
  private useRail(): boolean {
    return this.windowWidthVp >= 600;
  }

  /** 横竖屏 / 折叠切换后重读系统避让区：顶栏安全区、手势条高度与左侧挖孔同步，避免白条回流。 */
  private syncInsets(): void {
    if (this.mainWindow === undefined) {
      return;
    }
    let leftPx = 0;
    try {
      const sys = this.mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      this.topInsetPx = sys.topRect.height;
      this.topInset = this.getUIContext().px2vp(this.topInsetPx);
      leftPx = Math.max(leftPx, sys.leftRect.width);
    } catch (e) {
    }
    try {
      const cut = this.mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      leftPx = Math.max(leftPx, cut.leftRect.width);
    } catch (e) {
    }
    this.leftInset = this.getUIContext().px2vp(leftPx);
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

  private async applySystemBarStyle(): Promise<void> {
    if (this.mainWindow === undefined) {
      return;
    }
    const content = Theme.isLight() ? '#000000' : '#FFFFFF';
    try {
      await this.mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: content,
        navigationBarContentColor: content,
      });
    } catch (e) {
    }
    try {
      this.mainWindow.setWindowBackgroundColor(this.windowBgColor());
    } catch (e) {
    }
  }

  /** 冷启动首帧的窗口底色取官方 sys.color 背景实际值（随应用 colorMode），与根容器同色。 */
  private windowBgColor(): string {
    try {
      if (this.context !== undefined) {
        const res = $r('sys.color.ohos_id_color_background');
        const c = this.context.resourceManager.getColorSync(res.id);
        return '#' + (((c | 0xFF000000) >>> 0).toString(16).padStart(8, '0')).toUpperCase();
      }
    } catch (e) {
    }
    return Theme.isLight() ? '#F1F3F5' : '#000000';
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
          const sys = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
          this.topInsetPx = sys.topRect.height;
          this.topInset = this.getUIContext().px2vp(this.topInsetPx);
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
              this.topInsetPx = options.area.topRect.height;
              this.topInset = this.getUIContext().px2vp(this.topInsetPx);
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
    this.animateRailTo(id);
  }

  private hapticLight(): void {
    try {
      vibrator.startVibration({ type: 'preset', effectId: 'ohos.vibrator.preset.impact', count: 1 }, { id: 0, usage: 'touch' }).catch((err: Error) => {
      });
    } catch (e) {
    }
  }

  private animateRailTo(id: number): void {
    const targetY = this.clampRailY(id * 58);
    if (this.useRail()) {
      this.getUIContext().animateTo({
        duration: Motion.TAB_SLIDER_MS,
        curve: curves.springMotion(0.32, 0.9),
      }, () => {
        this.railY = targetY;
      });
    } else {
      this.railY = targetY;
    }
  }

  private clampRailY(y: number): number {
    const maxY = (TABS.length - 1) * 58;
    if (y < 0) {
      return 0;
    }
    if (y > maxY) {
      return maxY;
    }
    return y;
  }

  private railActiveId(): number {
    return this.railHover >= 0 ? this.railHover : this.tab;
  }

  private onRailPanStart(): void {
    this.railDragging = true;
    this.railStartY = this.clampRailY(this.tab * 58);
    this.railY = this.railStartY;
    this.railHover = this.tab;
    this.railLastVelocityY = 0;
    this.hapticLight();
  }

  private onRailPanUpdate(offsetY: number, velocityY: number): void {
    const y = this.clampRailY(this.railStartY + offsetY);
    this.railY = y;
    this.railLastVelocityY = velocityY;
    const hover = Math.max(0, Math.min(TABS.length - 1, Math.round(y / 58)));
    if (hover !== this.railHover) {
      this.railHover = hover;
      this.hapticLight();
    }
  }

  private onRailPanEnd(velocityY: number): void {
    if (!this.railDragging) {
      return;
    }
    const v = Math.abs(velocityY) > 0 ? velocityY : this.railLastVelocityY;
    const predicted = this.clampRailY(this.railY + v * 0.06);
    const target = Math.max(0, Math.min(TABS.length - 1, Math.round(predicted / 58)));
    this.railDragging = false;
    this.railHover = -1;
    this.railLastVelocityY = 0;
    if (target !== this.tab) {
      this.switchTab(target);
      this.animateRailTo(target);
    } else {
      this.animateRailTo(target);
    }
    this.hapticLight();
  }

  private onRailPanCancel(): void {
    if (this.railDragging) {
      this.railDragging = false;
      this.railHover = -1;
      this.railLastVelocityY = 0;
      this.animateRailTo(this.tab);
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
    // 简单页（设置/下载/登录/隐藏媒体）同名已在真实 NavPathStack 栈顶时跳过重复入栈，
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
    // 3. Secondary pages: hidden-media sub-pages, route interceptors, then pop.
    this.reconcileRoutesMirror();
    if (this.routes.length > 0) {
      const top = this.routes[this.routes.length - 1];
      if (top.name === ROUTE_HIDDEN && this.hiddenBackHandler !== undefined) {
        let handled = false;
        try {
          handled = this.hiddenBackHandler();
        } catch (e) {
        }
        if (handled) {
          return true;
        }
      }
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
      this.animateRailTo(prev);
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

  private titleFor(name: string): string {
    if (name === ROUTE_SETTINGS) {
      return '设置';
    }
    if (name === ROUTE_FAVORITES) {
      return '星标';
    }
    if (name === ROUTE_HISTORY) {
      return '浏览历史';
    }
    if (name === ROUTE_DETAIL) {
      return '作品详情';
    }
    if (name === ROUTE_VIEWER) {
      return '看图';
    }
    if (name === ROUTE_ACTOR) {
      return '画师主页';
    }
    if (name === ROUTE_NOVEL_READER) {
      return '小说阅读';
    }
    if (name === ROUTE_DOWNLOADS) {
      return '下载队列';
    }
    if (name === ROUTE_LOGIN) {
      return '登录 pixiv';
    }
    if (name === ROUTE_HIDDEN) {
      return '隐藏媒体';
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
    .title(this.titleFor(name))
    .backgroundColor(Theme.bgPrimary)
    // 所有二级页统一使用原生 NavDestination 进退场，不再绑定 geometryTransition 共享元素。
    .systemTransition(NavigationSystemTransitionType.DEFAULT)
    .onShown(() => {
      // 进场完成：统一复位导航锁并执行排队点击（含被系统打断的转场）。
      this.endNavLock();
    })
    .onHidden(() => {
      // 退场/被覆盖：同样复位锁，避免锁悬空吞掉后续点击。
      this.endNavLock();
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
      if (name === ROUTE_HIDDEN && this.hiddenBackHandler !== undefined) {
        let handled = false;
        try {
          handled = this.hiddenBackHandler();
        } catch (e) {
        }
        if (handled) {
          return true;
        }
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
    } else if (route.name === ROUTE_HIDDEN) {
      HiddenMediaHome({
        onBack: () => {
          this.back();
        },
        onBackHandler: (handler: () => boolean) => {
          this.hiddenBackHandler = handler;
        },
      })
    } else {
      Column({ space: 10 }) {
        Text('未知页面').fontSize(14).fontColor(Theme.textSecondary)
        Button('返回').onClick(() => this.back())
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
      }
    }
    .width('100%')
    .height('100%')
  }

  /** 横屏 / 宽屏左侧 Side Rail：独立跟随滑动块层（spring 动效）+ 玻璃胶囊容器，语义色对齐顶栏/Dock。 */
  @Builder
  sideRail() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 独立滑动指示块层：随当前 Tab 纵向平移，纯装饰不拦截点击。
      Row()
        .width(52)
        .height(52)
        .borderRadius(Radius.group)
        .backgroundColor(Theme.navHighlight)
        .border({ width: Theme.dockBorderWidth, color: Theme.dockBorder })
        .translate({ x: 6, y: 6 + this.railY })
        .hitTestBehavior(HitTestMode.None)
      Column({ space: 6 }) {
        ForEach(TABS, (item: TabItem) => {
          Column({ space: 3 }) {
            Icon({
              name: this.railActiveId() === item.id ? item.iconSelected : item.icon,
              iconSize: 21,
              color: this.railActiveId() === item.id ? Theme.accent : Theme.textSecondary,
            })
            Text(item.label)
              .fontSize(10)
              .fontWeight(this.railActiveId() === item.id ? FontWeight.Medium : FontWeight.Regular)
              .fontColor(this.railActiveId() === item.id ? Theme.accent : Theme.textSecondary)
          }
          .width(52)
          .height(52)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .borderRadius(Radius.group)
          .onClick(() => {
            if (this.tab !== item.id) {
              this.hapticLight();
              this.switchTab(item.id);
            }
          })
        }, (item: TabItem) => 'rail_' + item.id)
      }
      .padding(6)
      .alignItems(HorizontalAlign.Center)
      .gesture(
        PanGesture({ direction: PanDirection.Vertical, distance: 4 })
          .onActionStart(() => {
            this.onRailPanStart();
          })
          .onActionUpdate((event: GestureEvent) => {
            this.onRailPanUpdate(event.offsetY, event.velocityY);
          })
          .onActionEnd((event: GestureEvent) => {
            this.onRailPanEnd(event.velocityY);
          })
          .onActionCancel(() => {
            this.onRailPanCancel();
          }),
      )
    }
    .borderRadius(Radius.large)
    .backgroundBlurStyle(BlurStyle.COMPONENT_REGULAR, { adaptiveColor: AdaptiveColor.DEFAULT })
    .backgroundColor(Theme.headerScrim)
    .border({ width: Theme.dockBorderWidth, color: Theme.dockBorder })
    .shadow({ radius: 18, color: Theme.dockShadow, offsetX: 0, offsetY: 4 })
    .clip(true)
  }

  @Builder
  railWrap() {
    Column() {
      this.sideRail()
    }
    .width(72 + this.leftInset)
    .height('100%')
    .padding({ left: this.leftInset, top: 12, bottom: Math.max(this.bottomIndicatorHeight, 12) })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(Color.Transparent)
  }

  build() {
    Stack() {
      ForEach([this.themeTick], (tick: number) => {
        Stack() {
          GlassBackground()
          if (!this.ready) {
            Column({ space: 12 }) {
              LoadingProgress().width(34).height(34).color(Theme.accent)
              Text('正在初始化 Pexiov…').fontSize(13).fontColor(Theme.textSecondary)
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
          } else {
            Navigation(this.navStack) {
              Stack({ alignContent: Alignment.Bottom }) {
                if (USE_HDS_DOCK) {
                  // 备用原生轨道：DockHdsNative.ets（HdsTabs，开关默认 false）。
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
                } else {
                  Row() {
                    // 侧栏槽位常驻（仅宽度随断点 0 ↔ 72+leftInset 变化），禁止插入/移除首个兄弟节点，
                    // 否则内容 Column 子节点位置漂移会导致 tabContent 整棵页面卸载重建/重新请求。
                    Column() {
                      if (this.useRail()) {
                        this.railWrap()
                      }
                    }
                    .width(this.useRail() ? 72 + this.leftInset : 0)
                    .height('100%')
                    .clip(true)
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
                    .layoutWeight(1)
                    .height('100%')
                  }
                  .width('100%')
                  .height('100%')
                }

                if (!USE_HDS_DOCK && !this.useRail() && !this.searchEditing && !this.keyboardShown) {
                  DockGlassCustom({
                    activeTab: this.tab,
                    onSelect: (id: number) => {
                      this.switchTab(id);
                    },
                  })
                }
              }
              .width('100%')
              .height('100%')
              .onAreaChange((oldValue: Area, newValue: Area) => {
                const w = Number(newValue.width);
                const h = Number(newValue.height);
                this.windowWidthVp = w;
                this.windowHeightVp = h;
                AppStorage.setOrCreate('windowWidthVp', w);
                AppStorage.setOrCreate('windowHeightVp', h);
                DockMotion.resetDockVisibility();
                this.syncInsets();
              })
            }
            .mode(NavigationMode.Stack)
            .hideTitleBar(true)
            .navDestination(this.destinationBuilder)
            .backgroundColor(Theme.bgPrimary)
            .width('100%')
            .height('100%')
          }
        }
        .width('100%')
        .height('100%')
        .padding({ top: this.topInset })
      }, (tick: number) => 'theme_' + tick)
    }
    .width('100%')
    .height('100%')
    // 根容器铺与页面一致的官方背景色：状态栏避让区与主体同色，消除浅色顶部白条割裂。
    .backgroundColor(Theme.bgPrimary)
  }
}
