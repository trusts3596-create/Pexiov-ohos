import { common } from '@kit.AbilityKit';
import { AppState } from '../common/AppState';
import { Route, ROUTE_ACTOR, ROUTE_DETAIL, ROUTE_DOWNLOADS, ROUTE_HIDDEN, ROUTE_LOGIN, ROUTE_NOVEL_READER, ROUTE_SETTINGS, ROUTE_VIEWER } from '../common/Router';
import { DownloadManager } from '../services/DownloadManager';
import { AuthService } from '../services/AuthService';
import { GlassBackground, Theme } from '../components/Glass';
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
  label: string;
}

const TABS: TabItem[] = [
  { id: 0, icon: '✦', label: '推荐' },
  { id: 1, icon: '▲', label: '排行' },
  { id: 2, icon: '⌕', label: '搜索' },
  { id: 3, icon: '★', label: '星标' },
  { id: 4, icon: '◉', label: '我的' },
];

/**
 * Pexiov HarmonyOS root page (ArkUI).
 * Bottom navigation with five tabs; sub pages are pushed on a lightweight in-app route stack.
 */
@Entry
@Component
struct Index {
  @State ready: boolean = false;
  @State initError: string = '';
  @State tab: number = 0;
  @State routes: Route[] = [];
  private context: common.UIAbilityContext | undefined = undefined;

  async aboutToAppear(): Promise<void> {
    try {
      this.context = getContext(this) as common.UIAbilityContext;
      await AppState.get().init(this.context);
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

  private open(route: Route): void {
    const next: Route[] = this.routes.slice();
    next.push(route);
    this.routes = next;
  }

  private back(): void {
    if (this.routes.length > 0) {
      this.routes = this.routes.slice(0, this.routes.length - 1);
    }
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
    if (this.tab === 0) {
      RecommendPage({
        onOpen: (r: Route) => {
          this.open(r);
        },
      })
    } else if (this.tab === 1) {
      RankingPage({
        onOpen: (r: Route) => {
          this.open(r);
        },
      })
    } else if (this.tab === 2) {
      SearchPage({
        onOpen: (r: Route) => {
          this.open(r);
        },
      })
    } else if (this.tab === 3) {
      FavoritesPage({
        onOpen: (r: Route) => {
          this.open(r);
        },
      })
    } else {
      ProfilePage({
        onOpen: (r: Route) => {
          this.open(r);
        },
      })
    }
  }

  build() {
    Stack() {
      GlassBackground()
      Column() {
        if (!this.ready) {
          Column({ space: 12 }) {
            LoadingProgress().width(34).height(34).color(Theme.accent)
            Text('正在初始化 Pexiov…').fontSize(13).fontColor(Theme.textSecondary)
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
        } else if (this.routes.length > 0) {
          Column() {
            this.routeView(this.routes[this.routes.length - 1])
          }
          .layoutWeight(1)
          .width('100%')
        } else {
          Column() {
            if (this.initError.length > 0) {
              Text(this.initError).fontSize(11).fontColor(Theme.danger).padding(6)
            }
            Column() {
              this.tabContent()
            }
            .layoutWeight(1)
            .width('100%')

            // Liquid glass bottom navigation
            Row() {
              ForEach(TABS, (item: TabItem) => {
                Column({ space: 2 }) {
                  Text(item.icon)
                    .fontSize(18)
                    .fontColor(this.tab === item.id ? Theme.accent : Theme.textMuted)
                  Text(item.label)
                    .fontSize(10)
                    .fontColor(this.tab === item.id ? Theme.accent : Theme.textMuted)
                }
                .layoutWeight(1)
                .padding({ top: 8, bottom: 6 })
                .borderRadius(16)
                .backgroundColor(this.tab === item.id ? '#225B8DEF' : Color.Transparent)
                .onClick(() => {
                  this.tab = item.id;
                })
              }, (item: TabItem) => '' + item.id)
            }
            .width('94%')
            .margin({ bottom: 8, top: 4 })
            .padding({ left: 6, right: 6 })
            .borderRadius(24)
            .backgroundColor('#22FFFFFF')
            .border({ width: 1, color: Theme.glassBorder })
            .backdropBlur(18)
          }
          .layoutWeight(1)
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
