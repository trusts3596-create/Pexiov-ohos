import { common } from '@kit.AbilityKit';
import { Radius } from '../common/Radius';
import { KeyboardAvoidMode, window } from '@kit.ArkUI';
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
import { DownloadManager } from '../services/DownloadManager';
import { AuthService } from '../services/AuthService';
import { GlassBackground, Theme } from '../components/Glass';
import {
  Icon,
  ICON_FAVORITES,
  ICON_FAVORITES_FILL,
  ICON_PROFILE,
  ICON_RANKING,
  ICON_RECOMMEND,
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
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND, label: '推荐' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING, label: '排行' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: '搜索' },
  { id: 3, icon: ICON_FAVORITES, iconSelected: ICON_FAVORITES_FILL, label: '星标' },
  { id: 4, icon: ICON_PROFILE, iconSelected: ICON_PROFILE, label: '我的' },
];

const TAB_SEARCH: number = 2;

/**
 * Pexiov HarmonyOS root page (ArkUI).
 *
 * Navigation model:
 * - Five dock tabs are kept mounted (lazy on first visit) in a visibility stack so list scroll
 *   positions and results survive page pushes and tab switches.
 * - Pushed routes (detail / viewer / actor / novel / settings / login / downloads / hidden) are
 *   also kept mounted in a ForEach stack; only the top route is visible.
 * - System back (gesture / key) is handled in onBackPress with the priority:
 *   overlay -> keyboard -> top page interceptor (search editing/results, hidden sub-pages) ->
 *   route stack pop -> tab history -> return false so the system moves the task to background.
 */
@Entry
@Component
struct Index {
  @StorageProp('themeTick') @Watch('onThemeTick') themeTick: number = 0;
  @State ready: boolean = false;
  @State initError: string = '';
  @State tab: number = 0;
  @State routes: Route[] = [];
  @State visitedTabs: number[] = [0];
  @State visibleTick: number = 0;
  @State keyboardShown: boolean = false;
  @State searchEditing: boolean = false;
  // Safe-area insets (vp) derived from the system AvoidArea while in immersive full-screen layout.
  @State topInset: number = 0;
  @State bottomInset: number = 0;
  private topInsetPx: number = 0;
  private bottomSysPx: number = 0;
  private bottomIndPx: number = 0;
  private tabHistory: number[] = [];
  private hiddenBackHandler: (() => boolean) | undefined = undefined;
  private context: common.UIAbilityContext | undefined = undefined;
  private mainWindow: window.Window | undefined = undefined;

  async aboutToAppear(): Promise<void> {
    try {
      this.context = getContext(this) as common.UIAbilityContext;
      try {
        this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
      } catch (e) {
      }
      this.setupKeyboardObserver();
      await AppState.get().init(this.context);
      AppState.get().applyTheme();
      await DownloadManager.init(this.context);      await HiddenMediaStore.get().init(this.context);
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
  }

  /** Keep system bar foreground (status icons / gesture indicator) and window background in sync with the theme. */
  onThemeTick(): void {
    this.applySystemBarStyle();
  }

  private async applySystemBarStyle(): Promise<void> {
    if (this.mainWindow === undefined) {
      return;
    }
    const content = Theme.isLight() ? '#FF151B26' : '#FFFFFFFF';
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
      this.mainWindow.setWindowBackgroundColor(Theme.bgBottom);
    } catch (e) {
    }
  }

  private recomputeInsets(): void {
    const ui = this.getUIContext();
    this.topInset = ui.px2vp(this.topInsetPx);
    this.bottomInset = ui.px2vp(Math.max(this.bottomSysPx, this.bottomIndPx));
  }

  private readAvoidAreas(win: window.Window): void {
    try {
      const sys = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      this.topInsetPx = sys.topRect.height;
      this.bottomSysPx = sys.bottomRect.height;
    } catch (e) {
    }
    try {
      const ind = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      this.bottomIndPx = ind.bottomRect.height;
    } catch (e) {
    }
    this.recomputeInsets();
  }

  private setupKeyboardObserver(): void {
    if (this.context === undefined) {
      return;
    }
    try {
      window.getLastWindow(this.context).then((win: window.Window) => {
        this.mainWindow = win;
        this.applySystemBarStyle();
        this.readAvoidAreas(win);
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
              this.bottomSysPx = options.area.bottomRect.height;
              this.recomputeInsets();
            } else if (options.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
              this.bottomIndPx = options.area.bottomRect.height;
              this.recomputeInsets();
            }
          });
        } catch (e) {
        }
      }).catch((err: Error) => {
      });
    } catch (e) {
    }
  }

  private switchTab(id: number): void {
    if (id === this.tab) {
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
  }

  private open(route: Route): void {
    if (this.routes.length > 0) {
      const top = this.routes[this.routes.length - 1];
      if (routeIdentity(top) === routeIdentity(route)) {
        return;
      }
    }
    this.routes = this.routes.concat([route]);
  }

  private popRoute(): boolean {
    if (this.routes.length === 0) {
      return false;
    }
    this.routes = this.routes.slice(0, this.routes.length - 1);
    if (this.routes.length === 0) {
      this.visibleTick++;
    }
    return true;
  }

  private back(): void {
    this.popRoute();
  }

  /** System back (gesture / button) handler for the only entry page. */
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
    // 3. Pushed secondary pages: internal back handler (hidden media sub-pages), route interceptor, then pop.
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
      return true;
    }
    // 6. Root page: let the system handle it (moves the task to background).
    return false;
  }

  private activeTickFor(tabId: number): number {
    return this.tab === tabId && this.routes.length === 0 ? this.visibleTick : 0;
  }

  @Builder
  routeView(route: Route) {
    if (route.name === ROUTE_DETAIL) {
      DetailPage({
        seed: route.illust,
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
      .backgroundColor(Theme.bgTop)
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
            Stack() {
              // Base shell: kept mounted so tab pages keep their list state and scroll position.
              Column() {
                if (this.initError.length > 0) {
                  Text(this.initError).fontSize(11).fontColor(Theme.danger).padding(6)
                }
                Column() {
                  this.tabContent()
                }
                .layoutWeight(1)
                .width('100%')

                // Liquid glass bottom dock. Hidden while the search box is being edited or the soft
                // keyboard is up, so it is never squeezed, covered, or floating above the keyboard.
                if (!this.searchEditing && !this.keyboardShown) {
                  Row() {
                    ForEach(TABS, (item: TabItem) => {
                      Column({ space: 3 }) {
                        Icon({
                          name: this.tab === item.id ? item.iconSelected : item.icon,
                          iconSize: 21,
                          color: this.tab === item.id ? Theme.accent : Theme.textMuted,
                        })
                        Text(item.label)
                          .fontSize(10)
                          .fontColor(this.tab === item.id ? Theme.accent : Theme.textMuted)
                      }
                      .layoutWeight(1)
                      .padding({ top: 8, bottom: 6 })
                      .borderRadius(Radius.capsule)
                      .backgroundColor(this.tab === item.id ? Theme.dockActive : Color.Transparent)
                      .onClick(() => {
                        this.switchTab(item.id);
                      })
                    }, (item: TabItem) => '' + item.id)
                  }
                  .width('94%')
                  .margin({ bottom: 8, top: 4 })
                  .padding({ left: 6, right: 6 })
                  .borderRadius(Radius.capsule)
                  .backgroundColor(Theme.dock)
                  .border({ width: 1, color: Theme.glassBorder })
                  .backdropBlur(18)
                  .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 24 }))
                    .animation({ duration: 180, curve: Curve.EaseOut }))
                }
              }
              .width('100%')
              .height('100%')
              .visibility(this.routes.length === 0 ? Visibility.Visible : Visibility.Hidden)

              // Pushed pages: all kept mounted, only the top-most one is visible.
              ForEach(this.routes, (route: Route, index: number) => {
                Column() {
                  this.routeView(route)
                }
                .width('100%')
                .height('100%')
                .visibility(index === this.routes.length - 1 ? Visibility.Visible : Visibility.Hidden)
              }, (route: Route, index: number) => index + '_' + routeIdentity(route))
            }
            .width('100%')
            .height('100%')
            .padding({ top: this.topInset, bottom: this.bottomInset })
          }
        }
        .width('100%')
        .height('100%')
      }, (tick: number) => 'theme_' + tick)
    }
    .width('100%')
    .height('100%')
  }
}
