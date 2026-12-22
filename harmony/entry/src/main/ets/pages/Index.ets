import { common } from '@kit.AbilityKit';
import { SymbolGlyphModifier, display, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { vibrator } from '@kit.SensorServiceKit';
import { HdsTabs, HdsTabsController, HdsAnimationMode, HdsTabsFloatingStyle, hdsMaterial } from '@kit.UIDesignKit';
import { Radius } from '../common/Radius';
import { AppState } from '../common/AppState';
import { NavManager, routeIdentity } from '../common/NavManager';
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
} from '../common/Router';
import { HeroAnchor } from '../common/Hero';
import { Motion } from '../common/Motion';
import { DownloadManager } from '../services/DownloadManager';
import { AuthService } from '../services/AuthService';
import { GlassBackground, Theme } from '../components/Glass';
import {
  Icon,
  symbolOf,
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

// Dock icons mirror the upstream Android bottom bar (NexioIcons Promotions / Sort / Search /
// FavoritesFill / ContactsCircle); 星标 uses the upstream Favorites -> FavoritesFill state pair.
const TABS: TabItem[] = [
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND_FILL, label: '推荐' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING_FILL, label: '排行' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: '搜索' },
  { id: 3, icon: ICON_FAVORITES, iconSelected: ICON_FAVORITES_FILL, label: '星标' },
  { id: 4, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: '我的' },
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
  /** 官方 HdsTabs 控制器（页签切换/隐藏动画），同时供横屏 Side Rail 程序化同步。 */
  private hdsController: HdsTabsController = new HdsTabsController();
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
          this.setKeyboardShown(shown);
        } catch (e) {
        }
        try {
          win.on('avoidAreaChange', (options: window.AvoidAreaOptions) => {
            if (options.type === window.AvoidAreaType.TYPE_KEYBOARD) {
              const shown = options.area.bottomRect.height > 0;
              NavManager.setKeyboardVisible(shown);
              this.setKeyboardShown(shown);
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

  // ---------- tab switching (HdsTabs / Side Rail) ----------

  private hapticLight(): void {
    try {
      vibrator.startVibration({ type: 'preset', effectId: 'ohos.vibrator.preset.impact', count: 1 }, { id: 0, usage: 'touch' }).catch((err: Error) => {
      });
    } catch (e) {
    }
  }

  /** 程序化切换（Side Rail / 返回历史）时同步官方 HdsTabs 索引；未挂载时静默忽略。 */
  private syncHdsIndex(id: number): void {
    try {
      this.hdsController.changeIndex(id);
    } catch (e) {
    }
  }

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
    this.syncHdsIndex(id);
  }

  private onHdsTabBarClick(index: number): void {
    if (index === this.tab) {
      return;
    }
    this.hapticLight();
    if (this.visitedTabs.indexOf(index) < 0) {
      this.visitedTabs = this.visitedTabs.concat([index]);
    }
  }

  private onHdsChange(index: number): void {
    this.switchTab(index);
  }

  private setSearchEditing(editing: boolean): void {
    this.searchEditing = editing;
    this.syncHdsBarVisibility();
  }

  private setKeyboardShown(shown: boolean): void {
    this.keyboardShown = shown;
    this.syncHdsBarVisibility();
  }

  /** 搜索编辑/软键盘弹出时隐藏官方页签栏，退出后恢复显示。 */
  private syncHdsBarVisibility(): void {
    try {
      if (this.searchEditing || this.keyboardShown) {
        this.hdsController.applyHideAnimation(HdsAnimationMode.CLICK_ANIMATION);
      } else {
        this.hdsController.applyShowAnimation(HdsAnimationMode.CLICK_ANIMATION);
      }
    } catch (e) {
    }
  }

  /** 官方 BottomTabBarStyle + TabBarSymbol：图标用 sys.symbol.*，选中/未选中用 sys.color.* 语义色。 */
  private tabBarOf(item: TabItem): BottomTabBarStyle {
    const sym: TabBarSymbol = {
      normal: new SymbolGlyphModifier(symbolOf(item.icon)).fontColor([Theme.textSecondary]),
      selected: new SymbolGlyphModifier(symbolOf(item.iconSelected)).fontColor([Theme.accent]),
    };
    return BottomTabBarStyle.of(sym, item.label);
  }

  private floatingStyle(): HdsTabsFloatingStyle {
    const style: HdsTabsFloatingStyle = {
      barSideMargin: 12,
      barBottomMargin: Math.max(this.bottomIndicatorHeight - 8, 12),
      systemMaterialEffect: {
        materialType: hdsMaterial.MaterialType.ADAPTIVE,
        materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
      },
      thermoCtrl: true,
    };
    return style;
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

  private open(route: Route): void {
    // 上一次 hero 退场收尾尚未执行完就再次打开：先同步收尾，避免定时器误删新入栈路由。
    this.flushPendingPop();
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
      this.syncHdsIndex(prev);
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
              this.setSearchEditing(editing);
            },
          })
        }
        .width('100%')
        .height('100%')
        .visibility(this.tab === 2 ? Visibility.Visible : Visibility.Hidden)
      }
      if (this.visitedTabs.indexOf(3) >= 0) {
        Column() {
          FavoritesPage({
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
      if (this.visitedTabs.indexOf(4) >= 0) {
        Column() {
          ProfilePage({
            onOpen: (r: Route) => {
              this.open(r);
            },
            activeTick: this.activeTickFor(4),
          })
        }
        .width('100%')
        .height('100%')
        .visibility(this.tab === 4 ? Visibility.Visible : Visibility.Hidden)
      }
    }
    .width('100%')
    .height('100%')
  }

  /** Floating frosted-glass dock: pan-draggable slider + spring snap + haptic ticks. */
  /** 横屏 / 宽屏左侧窄边 Side Rail：避让左侧挖孔安全区，选中项用强调色胶囊。 */
  @Builder
  sideRail() {
    Column({ space: 10 }) {
      ForEach(TABS, (item: TabItem) => {
        Column({ space: 3 }) {
          Icon({
            name: this.tab === item.id ? item.iconSelected : item.icon,
            iconSize: 22,
            color: this.tab === item.id ? Theme.textContrary : Theme.textSecondary,
          })
          Text(item.label)
            .fontSize(10)
            .fontWeight(this.tab === item.id ? FontWeight.Medium : FontWeight.Regular)
            .fontColor(this.tab === item.id ? Theme.textContrary : Theme.textSecondary)
        }
        .width(56)
        .height(56)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .borderRadius(Radius.group)
        .backgroundColor(this.tab === item.id ? Theme.accent : Color.Transparent)
        .onClick(() => {
          if (this.tab !== item.id) {
            this.hapticLight();
            this.switchTab(item.id);
          }
        })
      }, (item: TabItem) => 'rail_' + item.id)
    }
    .width(72 + this.leftInset)
    .height('100%')
    .padding({ left: this.leftInset, top: 16, bottom: Math.max(this.bottomIndicatorHeight, 12) })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    // 与右侧内容区共用同一语义底色（透明贯穿上下安全区），不设独立实心底/分割线。
    .backgroundColor(Color.Transparent)
  }

  /** 官方 HdsTabs 悬浮页签栏（竖屏）：材质/模糊/选中态全部由 UIDesignKit 原生渲染。 */
  @Builder
  hdsBar() {
    HdsTabs({ barPosition: BarPosition.End, index: this.tab, controller: this.hdsController }) {
      TabContent() {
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
        }
      }
      .tabBar(this.tabBarOf(TABS[0]))

      TabContent() {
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
        }
      }
      .tabBar(this.tabBarOf(TABS[1]))

      TabContent() {
        if (this.visitedTabs.indexOf(2) >= 0) {
          Column() {
            SearchPage({
              onOpen: (r: Route) => {
                this.open(r);
              },
              onEditingChange: (editing: boolean) => {
                this.setSearchEditing(editing);
              },
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(TABS[2]))

      TabContent() {
        if (this.visitedTabs.indexOf(3) >= 0) {
          Column() {
            FavoritesPage({
              onOpen: (r: Route) => {
                this.open(r);
              },
              activeTick: this.activeTickFor(3),
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(TABS[3]))

      TabContent() {
        if (this.visitedTabs.indexOf(4) >= 0) {
          Column() {
            ProfilePage({
              onOpen: (r: Route) => {
                this.open(r);
              },
              activeTick: this.activeTickFor(4),
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(TABS[4]))
    }
    .width('100%')
    .height('100%')
    .barMode(BarMode.Fixed)
    .barFloatingStyle(this.floatingStyle())
    .barBackgroundBlurStyle(BlurStyle.COMPONENT_THICK, { adaptiveColor: AdaptiveColor.DEFAULT })
    .animationDuration(Motion.TAB_SLIDER_MS)
    .onTabBarClick((index: number) => {
      this.onHdsTabBarClick(index);
    })
    .onChange((index: number) => {
      this.onHdsChange(index);
    })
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
              Stack({ alignContent: Alignment.TopStart }) {
                if (this.useRail()) {
                  // 宽屏/横屏：条件渲染卸载 HdsTabs，仅保留 Side Rail + 常驻页签内容（无残留底部热区）。
                  Row() {
                    this.sideRail()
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
                } else {
                  Column() {
                    if (this.initError.length > 0) {
                      Text(this.initError).fontSize(11).fontColor(Theme.danger).padding(6)
                    }
                    this.hdsBar()
                  }
                  .width('100%')
                  .height('100%')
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
