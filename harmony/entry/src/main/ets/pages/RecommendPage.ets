import { AppState } from '../common/AppState';
import { Radius } from '../common/Radius';
import { Illust } from '../common/Types';
import { Route, ROUTE_LOGIN } from '../common/Router';
import { heroIdFor } from '../common/Hero';
import { Haptics } from '../common/Haptics';
import { PixivService } from '../services/PixivService';
import { AuthService } from '../services/AuthService';
import { GRID_MAX_WIDTH, GlassBackground, gridColumns, gridMargin, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { Icon, ICON_REFRESH } from '../components/Icon';

/** 首页推荐（对应上游推荐页：登录后按账号口味推荐，支持游标翻页）。 */
@Component
export struct RecommendPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('windowWidthVp') windowWidthVp: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  @State items: Illust[] = [];
  @State nextUrl: string = '';
  @State loading: boolean = false;
  @State loadingMore: boolean = false;
  @State error: string = '';
  @State loggedIn: boolean = false;
  @State headerH: number = 56;
  @Prop @Watch('onActiveTick') activeTick: number = 0;
  private loadedOnce: boolean = false;

  /** 横屏/宽屏（≥600vp，与 Side Rail 同断点）：顶栏悬浮 + 材质模糊，列表首屏加顶部留白。 */
  private wideHeader(): boolean {
    return this.windowWidthVp >= 600;
  }

  @Builder
  headerBar() {
    Row() {
      Text('推荐')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.textPrimary)
      Blank()
      if (this.loggedIn) {
        Row({ space: 4 }) {
          Icon({ name: ICON_REFRESH, iconSize: 14, color: Theme.accent })
          Text('刷新')
            .fontSize(13)
            .fontColor(Theme.accent)
        }
        .padding({ left: 6, top: 4, bottom: 4 })
        .onClick(() => {
          Haptics.light();
          this.reload();
        })
      }
    }
    .width('100%')
    .padding({ left: gridMargin(), right: gridMargin(), top: 14, bottom: 8 })
  }

  /** 横屏顶栏：官方 backgroundBlurStyle 实时模糊 + 轻量兜底 + 下缘羽化渐隐。 */
  @Builder
  glassHeader() {
    Column() {
      Column() {
        this.headerBar()
      }
      .width('100%')
      .backgroundBlurStyle(BlurStyle.COMPONENT_THICK, { adaptiveColor: AdaptiveColor.DEFAULT })
      .backgroundColor(Theme.headerScrim)
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.headerH = Number(newValue.height);
      })
      .hitTestBehavior(HitTestMode.Transparent)
      Row()
        .width('100%')
        .height(14)
        .linearGradient({ angle: 180, colors: [[Theme.headerScrim, 0], [Theme.headerFade, 1]] })
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .position({ x: 0, y: 0 })
    .hitTestBehavior(HitTestMode.Transparent)
  }

  aboutToAppear(): void {
    this.refreshIfNeeded();
  }

  /** Fired by the shell when this tab becomes visible again (kept mounted across routes/tabs). */
  onActiveTick(): void {
    if (this.activeTick > 0) {
      this.refreshIfNeeded();
    }
  }

  /** Called by the shell when this tab becomes visible again (e.g. after login). */
  refreshIfNeeded(): void {
    const nowLogged = AuthService.loggedIn;
    this.loggedIn = nowLogged;
    if (nowLogged && !this.loadedOnce && !this.loading) {
      this.reload();
    }
  }

  async reload(): Promise<void> {
    this.loading = true;
    this.error = '';
    this.items = [];
    this.nextUrl = '';
    try {
      const batch = await PixivService.recommended('');
      this.items = batch.items;
      this.nextUrl = batch.nextUrl === null ? '' : batch.nextUrl;
      if (this.items.length === 0 && PixivService.lastError.length > 0) {
        this.error = PixivService.lastError;
      }
      this.loadedOnce = true;
    } finally {
      this.loading = false;
    }
  }

  async loadMore(): Promise<void> {
    if (this.nextUrl.length === 0 || this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    try {
      const batch = await PixivService.recommended(this.nextUrl);
      const known = new Set<number>(this.items.map((i: Illust) => i.id));
      batch.items.forEach((item: Illust) => {
        if (!known.has(item.id)) {
          this.items = this.items.concat([item]);
          known.add(item.id);
        }
      });
      this.nextUrl = batch.nextUrl === null ? '' : batch.nextUrl;
    } finally {
      this.loadingMore = false;
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackground()
      Column() {
        if (!this.wideHeader()) {
          this.headerBar()
        }

        if (!this.loggedIn) {
          Column({ space: 12 }) {
            Text('登录后可查看个性化推荐')
              .fontSize(15)
              .fontColor(Theme.textPrimary)
            Text('推荐接口需要 pixiv 登录态。你也可以直接在「排行」「搜索」「星标」浏览公开内容。')
              .fontSize(12)
              .fontColor(Theme.textSecondary)
              .textAlign(TextAlign.Center)
            Button('去登录')
              .fontSize(14)
              .backgroundColor(Theme.accentStrong)
              .onClick(() => {
                this.onOpen(new Route(ROUTE_LOGIN));
              })
          }
          .width('86%')
          .padding(20)
          .margin({ top: 60 })
          .borderRadius(Radius.medium)
          .backgroundColor(Theme.glass)
          .border({ width: 1, color: Theme.glassBorder })
        } else if (this.loading) {
          StatusHint({ text: '正在加载推荐…', loading: true })
        } else if (this.error.length > 0 && this.items.length === 0) {
          StatusHint({
            text: this.error,
            loading: false,
            onRetry: () => {
              this.reload();
            },
          })
        } else if (this.items.length === 0) {
          StatusHint({
            text: '暂无推荐内容',
            loading: false,
            onRetry: () => {
              this.reload();
            },
          })
        } else {
          Scroll() {
            Column({ space: 10 }) {
              IllustGrid({
                items: this.items,
                columns: gridColumns(AppState.get().columns),
                heroTab: 'recommend',
                onTap: (illust: Illust) => {
                  this.onOpen(new Route('detail', illust, undefined, undefined, undefined, heroIdFor('recommend', illust.id)));
                },
              })
              if (this.nextUrl.length > 0) {
                Button(this.loadingMore ? '加载中…' : '加载更多')
                  .fontSize(13)
                  .backgroundColor(Theme.glassStrong)
                  .fontColor(Theme.textPrimary)
                  .enabled(!this.loadingMore)
                  .onClick(() => {
                    this.loadMore();
                  })
              } else {
                Text('已经到底了')
                  .fontSize(12)
                  .fontColor(Theme.textMuted)
                  .margin({ top: 4, bottom: 8 })
              }
            }
            .padding({ left: gridMargin(), right: gridMargin(), top: this.wideHeader() ? this.headerH + 10 : 0, bottom: dockContentInset(this.bottomIndicatorHeight) })
            .width('100%')
            .constraintSize({ maxWidth: GRID_MAX_WIDTH })
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .align(Alignment.Top)
          .onDidScroll((xOffset: number, yOffset: number, state: ScrollState) => {
            DockMotion.scroll(yOffset, state);
          })
        }
      }
      .width('100%')
      .height('100%')
    if (this.wideHeader()) {
      this.glassHeader()
    }
  }
  .width('100%')
  .height('100%')
  .onAppear(() => {
      this.refreshIfNeeded();
    })
  }
}
