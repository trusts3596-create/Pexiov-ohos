import { AppState } from '../common/AppState';
import { Radius } from '../common/Radius';
import { Illust } from '../common/Types';
import { Route, ROUTE_LOGIN } from '../common/Router';
import { heroIdFor } from '../common/Hero';
import { Haptics } from '../common/Haptics';
import { PixivService } from '../services/PixivService';
import { TOP_INSET_FALLBACK_VP } from '../common/WindowSafeArea';
import { FeedFetchResult, FeedQueryRunner, FeedRunOutcome, FeedStatus, nextFeedNonce, QuerySpec } from '../services/FeedQuery';
import { AuthService } from '../services/AuthService';
import { GRID_MAX_WIDTH, GlassBackground, GlassHeader, gridMargin, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { Icon, ICON_REFRESH } from '../components/Icon';
import { I18n } from '../common/I18n';

/** 首页推荐（对应上游推荐页：登录后按账号口味推荐，支持游标翻页）。 */
@Component
export struct RecommendPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('windowWidthVp') @Watch('onWindowWidthChanged') windowWidthVp: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  @State items: Illust[] = [];
  @State nextUrl: string = '';
  @State loading: boolean = false;
  @State loadingMore: boolean = false;
  @State error: string = '';
  @State feedStatus: FeedStatus = 'loading';
  @State loggedIn: boolean = false;
  @StorageProp('topInsetVp') topInset: number = TOP_INSET_FALLBACK_VP;
  @State headerH: number = 56;
  @Prop @Watch('onActiveTick') activeTick: number = 0;
  /** 鸿蒙 7 智感握持：0 未握持 / 1 左手 / 2 右手 / 3 双手（辅助高亮，不支持时保持 0）。 */
  @StorageProp('holdingHand') holdingHand: number = 0;
  private loadedOnce: boolean = false;
  private queryRunner: FeedQueryRunner = new FeedQueryRunner();

  /** 断点切换后重置顶栏实测高度，等待新宽度下 GlassHeader 重新测量，清除横屏残留留白。 */
  onWindowWidthChanged(): void {
    this.headerH = 56;
  }

  @Builder
  headerBar() {
    Row() {
      Text(I18n.t('recommend_title', '推荐'))
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.textPrimary)
      Blank()
      if (this.loggedIn) {
        // 无文字悬浮图标（与放大镜同一描边线宽 / 圆角风格）：仅保留形状与图标语义，文字走无障碍标签。
        // 智感握持仅做「辅助高亮」：握持时描边加重、底色加深一档；未握持/不支持时保持默认可点。
        Row() {
          Icon({ name: ICON_REFRESH, iconSize: 16, color: Theme.accent })
        }
        .width(40)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .borderRadius(Radius.capsule)
        .border({ width: 1, color: this.holdingHand > 0 ? Theme.accent : Theme.cardBorder })
        .backgroundColor(this.holdingHand > 0 ? Theme.bgControl : Theme.glass)

        .accessibilityText(I18n.t('recommend_refresh_a11y', '刷新推荐'))
        .onClick(() => {
          Haptics.light();
          this.reload();
        })
      }
    }
    .width('100%')
    // 与下方网格同一最大宽度并居中：横屏/超宽屏时标题左缘与网格左缘严格对齐。
    .constraintSize({ maxWidth: GRID_MAX_WIDTH })
    .padding({ left: gridMargin(), right: gridMargin(), top: 14, bottom: 8 })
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
    const spec: QuerySpec = {
      scope: 'recommend',
      query: '',
      rankingMode: '',
      date: '',
      sort: 0,
      filters: 'loggedIn=' + (this.loggedIn ? '1' : '0'),
      page: 1,
      cursor: '',
      forceRefresh: true,
      refreshNonce: nextFeedNonce(),
    };
    const seqAt: number = this.queryRunner.latestSeq + 1;
    this.loading = true;
    this.error = '';
    this.feedStatus = 'loading';
    try {
      const out: FeedRunOutcome = await this.queryRunner.run(spec, async (): Promise<FeedFetchResult> => {
        const batch = await PixivService.recommended(spec.cursor, spec.forceRefresh, spec.refreshNonce);
        const errText: string = PixivService.lastError;
        const next: string = batch.nextUrl === null ? '' : batch.nextUrl;
        return {
          items: batch.items,
          nextUrl: next,
          nextPage: 1,
          endReached: next.length === 0,
          error: batch.items.length === 0 ? errText : '',
        };
      });
      if (out.seq !== this.queryRunner.latestSeq || out.stale) {
        return;
      }
      this.nextUrl = out.nextUrl;
      if (out.error.length > 0) {
        this.items = [];
        this.error = out.error;
        this.feedStatus = 'error';
      } else {
        this.items = out.items;
        this.feedStatus = out.items.length === 0 ? 'empty' : 'success';
      }
      this.loadedOnce = true;
    } catch (e) {
      this.items = [];
      this.error = e instanceof Error ? e.message : I18n.t('recommend_failed', '推荐加载失败，请重试');
      this.feedStatus = 'error';
      this.loadedOnce = true;
    } finally {
      if (seqAt === this.queryRunner.latestSeq) {
        this.loading = false;
      }
    }
  }

  async loadMore(): Promise<void> {
    if (this.nextUrl.length === 0 || this.loadingMore || this.loading) {
      return;
    }
    const spec: QuerySpec = {
      scope: 'recommend',
      query: '',
      rankingMode: '',
      date: '',
      sort: 0,
      filters: 'loggedIn=' + (this.loggedIn ? '1' : '0'),
      page: 1,
      cursor: this.nextUrl,
      forceRefresh: false,
      refreshNonce: nextFeedNonce(),
    };
    const seqAt: number = this.queryRunner.latestSeq + 1;
    this.loadingMore = true;
    try {
      const out: FeedRunOutcome = await this.queryRunner.run(spec, async (): Promise<FeedFetchResult> => {
        const batch = await PixivService.recommended(spec.cursor, spec.forceRefresh, spec.refreshNonce);
        const errText: string = PixivService.lastError;
        const next: string = batch.nextUrl === null ? '' : batch.nextUrl;
        return {
          items: batch.items,
          nextUrl: next,
          nextPage: 1,
          endReached: next.length === 0,
          error: batch.items.length === 0 ? errText : '',
        };
      });
      if (out.seq !== this.queryRunner.latestSeq || out.stale) {
        return;
      }
      if (out.error.length > 0) {
        this.error = out.error;
        this.feedStatus = 'error';
      } else {
        const known = new Set<number>(this.items.map((i: Illust) => i.id));
        const merged: Illust[] = this.items.slice();
        out.items.forEach((item: Illust) => {
          if (!known.has(item.id)) {
            merged.push(item);
            known.add(item.id);
          }
        });
        this.items = merged;
        this.nextUrl = out.nextUrl;
        this.feedStatus = this.items.length === 0 ? 'empty' : 'success';
      }
    } catch (e) {
      this.error = e instanceof Error ? e.message : I18n.t('recommend_failed', '推荐加载失败，请重试');
      this.feedStatus = 'error';
    } finally {
      if (seqAt === this.queryRunner.latestSeq) {
        this.loadingMore = false;
      }
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackground()
      Column() {
        if (!this.loggedIn) {
          Column({ space: 12 }) {
            Text(I18n.t('recommend_need_login', '登录后可查看个性化推荐'))
              .fontSize(15)
              .fontColor(Theme.textPrimary)
            Text(I18n.t('recommend_need_login_desc', '推荐接口需要 pixiv 登录态。你也可以直接在「排行」「搜索」「星标」浏览公开内容。'))
              .fontSize(12)
              .fontColor(Theme.textSecondary)
              .textAlign(TextAlign.Center)
            Button(I18n.t('recommend_go_login', '去登录'))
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
        } else if (this.feedStatus === 'loading') {
          StatusHint({ text: I18n.t('recommend_loading', '正在加载推荐…'), loading: true })
        } else if (this.feedStatus === 'error') {
          StatusHint({
            text: this.error.length > 0 ? this.error : I18n.t('recommend_failed', '推荐加载失败，请重试'),
            loading: false,
            onRetry: () => {
              this.reload();
            },
          })
        } else if (this.feedStatus === 'empty') {
          StatusHint({
            text: I18n.t('recommend_empty', '暂无推荐内容'),
            loading: false,
            onRetry: () => {
              this.reload();
            },
          })
        } else {
          Scroll() {
            // 内容超 GRID_MAX_WIDTH 时包裹一层居中容器：横屏/超宽屏下网格相对可见区居中，左右留白对称；
            // 窄屏（内容未达上限）时外层 100% 与内层同宽，行为不变。
            Column() {
              Column({ space: 10 }) {
              IllustGrid({
                items: this.items,
                columns: AppState.get().columns,
                heroTab: 'recommend',
                onTap: (illust: Illust) => {
                  this.onOpen(new Route('detail', illust, undefined, undefined, undefined, heroIdFor('recommend', illust.id)));
                },
              })
              if (this.nextUrl.length > 0) {
                Button(this.loadingMore ? I18n.t('common_loading_more', '加载中…') : I18n.t('common_load_more', '加载更多'))
                  .fontSize(13)
                  .backgroundColor(Theme.glassStrong)
                  .fontColor(Theme.textPrimary)
                  .enabled(!this.loadingMore)
                  .onClick(() => {
                    this.loadMore();
                  })
              } else {
                Text(I18n.t('common_end_reached', '已经到底了'))
                  .fontSize(12)
                  .fontColor(Theme.textMuted)
                  .margin({ top: 4, bottom: 8 })
              }
              }
              .padding({ left: gridMargin(), right: gridMargin(), top: this.headerH + 10, bottom: dockContentInset(this.bottomIndicatorHeight) })
              .width('100%')
              .constraintSize({ maxWidth: GRID_MAX_WIDTH })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .align(Alignment.Top)
          .onDidScroll((xOffset: number, yOffset: number, state: ScrollState) => {
            DockMotion.scroll(yOffset, state);
          })
          .onReachStart(() => {
            DockMotion.revealDock();
          })
        }
      }
      .width('100%')
      .height('100%')
    GlassHeader({
      insetTop: this.topInset,
      onHeight: (h: number) => {
        this.headerH = h;
      },
    }) {
      Column() {
        this.headerBar()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
  }
  .width('100%')
  .height('100%')
  .onAppear(() => {
      this.refreshIfNeeded();
    })
  }
}
