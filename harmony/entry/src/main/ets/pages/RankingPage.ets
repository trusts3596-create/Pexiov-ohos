import { AppState } from '../common/AppState';
import { Radius } from '../common/Radius';
import { Illust } from '../common/Types';
import { Route } from '../common/Router';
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
import { SEGMENT_SCALE_IDLE, SEGMENT_SWITCH_CURVE, SEGMENT_SWITCH_MS } from '../common/SegmentMotion';
import { Motion } from '../common/Motion';
import { dockBlurScale, dockBlurStyle, dockScrimFor, normalizeDockBlurMode } from '../common/DockBlur';
import { I18n } from '../common/I18n';

interface RankingChip {
  value: string;
  /** 多语言 key（I18n.t 查表，缺译文回退 RankingChip 的 zh 原文）。 */
  label: string;
  r18: boolean;
}

// 排行分段：label = 多语言 key；排名模式（daily/weekly/…）与上游一致，不随语言变化。
const CHIPS: RankingChip[] = [
  { value: 'daily', label: 'ranking_chip_daily', r18: false },
  { value: 'weekly', label: 'ranking_chip_weekly', r18: false },
  { value: 'monthly', label: 'ranking_chip_monthly', r18: false },
  { value: 'rookie', label: 'ranking_chip_rookie', r18: false },
  { value: 'original', label: 'ranking_chip_original', r18: false },
  { value: 'male', label: 'ranking_chip_male', r18: false },
  { value: 'female', label: 'ranking_chip_female', r18: false },
  { value: 'daily_r18', label: 'ranking_chip_daily_r18', r18: true },
  { value: 'weekly_r18', label: 'ranking_chip_weekly_r18', r18: true },
  { value: 'male_r18', label: 'ranking_chip_male_r18', r18: true },
  { value: 'female_r18', label: 'ranking_chip_female_r18', r18: true },
];

/** 排行分段的简体中文原文（缺译文回退，不裸露 key）。 */
function rankingChipZh(value: string): string {
  if (value === 'daily') {
    return '日排行';
  }
  if (value === 'weekly') {
    return '周排行';
  }
  if (value === 'monthly') {
    return '月排行';
  }
  if (value === 'rookie') {
    return '新人';
  }
  if (value === 'original') {
    return '原创';
  }
  if (value === 'male') {
    return '男性向';
  }
  if (value === 'female') {
    return '女性向';
  }
  if (value === 'daily_r18') {
    return 'R-18 日';
  }
  if (value === 'weekly_r18') {
    return 'R-18 周';
  }
  if (value === 'male_r18') {
    return 'R-18 男性向';
  }
  return 'R-18 女性向';
}

/** 排行榜（对应上游排行页：网页排行 + 登录后的 app-api R18 排行）。 */
@Component
export struct RankingPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('windowWidthVp') @Watch('onWindowWidthChanged') windowWidthVp: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  @State mode: string = 'daily';
  @State items: Illust[] = [];
  @State page: number = 1;
  @State loading: boolean = false;
  @State error: string = '';
  @State feedStatus: FeedStatus = 'loading';
  @State loggedIn: boolean = false;
  @State r18Allowed: boolean = false;
  @StorageProp('topInsetVp') topInset: number = TOP_INSET_FALLBACK_VP;
  @State headerH: number = 56;
  /** 鸿蒙 7 智感握持：右上角刷新槽位与 For you 保持一致的高亮反馈。 */
  @StorageProp('holdingHand') holdingHand: number = 0;
  @State ballX: number = 0;
  @State ballW: number = 40;
  @State ballPulse: boolean = false;
  @StorageProp('dockBlurMode') dockBlurMode: string = 'balanced';
  @StorageProp('ambientDock') ambientDock: number = 1;
  @StorageProp('ambientLevel') ambientLevel: number = 1;
  @StorageProp('ambientBlend') ambientBlend: number = 0.5;
  private queryRunner: FeedQueryRunner = new FeedQueryRunner();
  private retryReset: boolean = true;
  private chipCenters: Map<string, Array<number>> = new Map<string, Array<number>>();
  private ballDragging: boolean = false;
  private ballDragStartX: number = 0;
  private ballLastV: number = 0;

  private boardBlurStyle(): BlurStyle {
    return dockBlurStyle(normalizeDockBlurMode(this.dockBlurMode));
  }

  private boardBlurScale(): number {
    return dockBlurScale(normalizeDockBlurMode(this.dockBlurMode));
  }

  private boardScrim(): string {
    return dockScrimFor(normalizeDockBlurMode(this.dockBlurMode), Theme.isLight(), this.ambientDock !== 0, this.ambientLevel, this.ambientBlend);
  }

  private syncBallFor(value: string): void {
    const measure = this.chipCenters.get(value);
    if (measure === undefined) {
      return;
    }
    this.getUIContext().animateTo({ duration: SEGMENT_SWITCH_MS, curve: SEGMENT_SWITCH_CURVE }, () => {
      this.ballX = measure[0];
      this.ballW = Math.max(measure[1] + 6, 40);
    });
  }

  /** 光球可覆盖测得区间的边界（未测得的胶囊在滚动后补测）。 */
  private ballMinCenter(): number {
    let min = Number.MAX_VALUE;
    this.chipCenters.forEach((measure: Array<number>) => {
      if (measure[0] < min) {
        min = measure[0];
      }
    });
    return min === Number.MAX_VALUE ? this.ballX : min;
  }

  private ballMaxCenter(): number {
    let max = -1;
    this.chipCenters.forEach((measure: Array<number>) => {
      if (measure[0] > max) {
        max = measure[0];
      }
    });
    return max < 0 ? this.ballX : max;
  }

  private nearestChipValueFor(center: number): string {
    let best = this.mode;
    let dist = Number.MAX_VALUE;
    this.chipCenters.forEach((measure: Array<number>, key: string) => {
      const d = Math.abs(measure[0] - center);
      if (d < dist) {
        dist = d;
        best = key;
      }
    });
    return best;
  }

  private ballDragStart(): void {
    if (this.chipCenters.size === 0) {
      return;
    }
    this.ballDragging = true;
    this.ballDragStartX = this.ballX;
    this.ballLastV = 0;
  }

  private ballDragUpdate(offsetX: number, velocityX: number): void {
    if (!this.ballDragging) {
      return;
    }
    const min = this.ballMinCenter();
    const max = this.ballMaxCenter();
    let x = this.ballDragStartX + offsetX;
    if (x < min) {
      x = min;
    }
    if (x > max) {
      x = max;
    }
    this.ballX = x;
    this.ballLastV = velocityX;
  }

  private ballDragEnd(velocityX: number): void {
    if (!this.ballDragging) {
      return;
    }
    this.ballDragging = false;
    const v = Math.abs(velocityX) > 0 ? velocityX : this.ballLastV;
    let predicted = this.ballX + v * 0.06;
    const min = this.ballMinCenter();
    const max = this.ballMaxCenter();
    if (predicted < min) {
      predicted = min;
    }
    if (predicted > max) {
      predicted = max;
    }
    const target = this.nearestChipValueFor(predicted);
    const chip = CHIPS.find((c: RankingChip) => c.value === target);
    const gated = chip !== undefined && chip.r18 && (!this.loggedIn || !this.r18Allowed);
    if (!gated && target !== this.mode) {
      this.selectMode(target, chip !== undefined ? chip.r18 : false);
    }
    if (this.mode !== target) {
      const anchor = this.chipCenters.get(this.mode);
      if (anchor !== undefined) {
        this.getUIContext().animateTo({ duration: SEGMENT_SWITCH_MS, curve: SEGMENT_SWITCH_CURVE }, () => {
          this.ballX = anchor[0];
          this.ballW = Math.max(anchor[1] + 6, 40);
        });
      }
    }
    this.ballLastV = 0;
  }

  private ballDragCancel(): void {
    if (!this.ballDragging) {
      return;
    }
    this.ballDragging = false;
    this.ballLastV = 0;
    this.syncBallFor(this.mode);
  }

  /** 刷新触发：光球一次克制的高亮脉冲（仅透明度，无贴图）。 */
  private pulseBall(): void {
    try {
      this.getUIContext().animateTo({ duration: 120, curve: Curve.EaseOut }, () => {
        this.ballPulse = true;
      });
      this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut, delay: 150 }, () => {
        this.ballPulse = false;
      });
    } catch (e) {
    }
  }

  /** 断点切换后重置顶栏实测高度，等待新宽度下 GlassHeader 重新测量，清除横屏残留留白。 */
  onWindowWidthChanged(): void {
    this.headerH = 56;
  }

  @Builder
  headerBar() {
    // 紧凑单行：标题 + 横向滚动分类条 + 刷新，压缩顶栏高度让首屏多显示一行卡片。
    Row() {
      Text(I18n.t('ranking_title', '排行'))
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.textPrimary)
        .flexShrink(0)
      Scroll() {
        Stack({ alignContent: Alignment.Start }) {
          Row({ space: 6 }) {
            ForEach(CHIPS, (chip: RankingChip) => {
              Text(I18n.t(chip.label, rankingChipZh(chip.value)))
                .fontSize(12)
                .maxLines(1)
                .fontColor(this.mode === chip.value ? Theme.textContrary : (chip.r18 && !this.r18Allowed ? Theme.textMuted : Theme.textSecondary))
                .backgroundColor(this.mode === chip.value ? Theme.accentStrong : Theme.glass)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .borderRadius(Radius.capsule)
                .border({ width: 1, color: Theme.glassBorder })
                .scale({ x: this.mode === chip.value ? 1 : SEGMENT_SCALE_IDLE, y: this.mode === chip.value ? 1 : SEGMENT_SCALE_IDLE })
                .animation({ duration: SEGMENT_SWITCH_MS, curve: SEGMENT_SWITCH_CURVE })
                .onAreaChange((oldValue: Area, newValue: Area) => {
                  const ox = newValue.position.x === undefined ? 0 : Number(newValue.position.x);
                  const center = ox + Number(newValue.width) / 2;
                  this.chipCenters.set(chip.value, [center, Number(newValue.width)]);
                  if (chip.value === this.mode) {
                    this.syncBallFor(chip.value);
                  }
                })
                .onClick(() => {
                  this.selectMode(chip.value, chip.r18);
                })
            }, (chip: RankingChip) => chip.value)
          }
          .padding({ left: 2, right: 2 })

          // 小光球：官方 Theme.accent 低透明度光标垫（克制高光，无贴图/辉光）。
          // 置顶承接横向拖拽：跟手 + clamp，松手 0.06s 速度预测吸附并选中目标胶囊。
          Column()
            .width(this.ballW)
            .height(24)
            .borderRadius(12)
            .backgroundColor(Theme.accent)
            .border({ width: 0.75, color: Theme.cardBorder })
            .opacity(this.ballPulse ? 0.32 : 0.18)
            .translate({ x: this.ballX - this.ballW / 2, y: 0 })
            .hitTestBehavior(HitTestMode.Block)
            .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 3 })
              .onActionStart(() => {
                this.ballDragStart();
              })
              .onActionUpdate((event: GestureEvent) => {
                this.ballDragUpdate(event.offsetX, event.velocityX);
              })
              .onActionEnd((event: GestureEvent) => {
                this.ballDragEnd(event.velocityX);
              })
              .onActionCancel(() => {
                this.ballDragCancel();
              }))
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Start)
      .layoutWeight(1)
      .clip(true)
      .padding({ left: 4, right: 4, top: 3, bottom: 3 })
      .borderRadius(Radius.capsule)
      .border({ width: 1, color: Theme.cardBorder })
      .backgroundBlurStyle(this.boardBlurStyle(), { adaptiveColor: AdaptiveColor.DEFAULT, scale: this.boardBlurScale() })
      .backgroundColor(this.boardScrim())
      .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })
      .margin({ left: 10, right: 10 })
      // 右上角刷新槽位与 For you 对齐：同 40x40 圆形描边按钮 + 同点击事件口径。
      Row() {
        Icon({ name: ICON_REFRESH, iconSize: 16, color: Theme.accent })
      }
      .id('ranking_refresh_btn')
      .width(40)
      .height(40)
      .flexShrink(0)
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
      .borderRadius(Radius.capsule)
      .border({ width: 1, color: this.holdingHand > 0 ? Theme.accent : Theme.cardBorder })
      .backgroundColor(this.holdingHand > 0 ? Theme.bgControl : Theme.glass)
      .accessibilityText(I18n.t('ranking_refresh', '刷新'))
      .onClick(() => {
        this.onRefreshTap();
      })
    }
    .width('100%')
    // 与下方网格同一最大宽度并居中：横屏/超宽屏时标题左缘与网格左缘严格对齐。
    .constraintSize({ maxWidth: GRID_MAX_WIDTH })
    .padding({ left: gridMargin(), right: gridMargin(), top: 14, bottom: 8 })
  }

  aboutToAppear(): void {
    this.syncFlags();
    this.load(true);
  }

  /** 统一刷新入口：切周期与右上角刷新按钮都走 load(true) → 新 refreshNonce/新 cacheKey/新 seq。 */
  private onRefreshTap(): void {
    Haptics.light();
    this.pulseBall();
    this.load(true);
  }

  private syncFlags(): void {
    this.loggedIn = AuthService.loggedIn;
    this.r18Allowed = AppState.get().r18;
  }

  async load(reset: boolean): Promise<void> {
    this.syncFlags();
    const modeAt: string = this.mode;
    const pageAt: number = reset ? 1 : this.page + 1;
    const spec: QuerySpec = {
      scope: 'ranking',
      query: '',
      rankingMode: modeAt,
      date: '',
      sort: 0,
      filters: 'loggedIn=' + (this.loggedIn ? '1' : '0') + '&r18Allowed=' + (this.r18Allowed ? '1' : '0'),
      page: pageAt,
      cursor: '',
      forceRefresh: reset,
      refreshNonce: nextFeedNonce(),
    };
    const seqAt: number = this.queryRunner.latestSeq + 1;
    this.retryReset = reset;
    this.loading = true;
    this.error = '';
    if (reset) {
      this.items = [];
    }
    if (reset || this.items.length === 0) {
      this.feedStatus = 'loading';
    }
    try {
      const out: FeedRunOutcome = await this.queryRunner.run(spec, async (): Promise<FeedFetchResult> => {
        const list = await PixivService.ranking(spec.rankingMode, spec.page, spec.date, spec.forceRefresh, spec.refreshNonce);
        const errText: string = PixivService.lastError;
        return {
          items: list,
          nextUrl: '',
          nextPage: spec.page,
          endReached: list.length < 30,
          error: list.length === 0 ? errText : '',
        };
      });
      if (out.seq !== this.queryRunner.latestSeq || out.stale) {
        return;
      }
      if (out.error.length > 0) {
        this.error = out.error;
        if (reset) {
          this.items = [];
        }
        this.feedStatus = 'error';
      } else {
        if (reset) {
          this.items = out.items;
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
        }
        this.page = out.nextPage;
        this.feedStatus = this.items.length === 0 ? 'empty' : 'success';
      }
    } catch (e) {
      if (seqAt === this.queryRunner.latestSeq) {
        this.error = e instanceof Error && e.message.length > 0 ? e.message : I18n.t('ranking_failed', '排行加载失败，请重试');
        if (reset) {
          this.items = [];
        }
        this.feedStatus = 'error';
      }
    } finally {
      if (seqAt === this.queryRunner.latestSeq) {
        this.loading = false;
      }
    }
  }

  private selectMode(value: string, r18: boolean): void {
    if (value === this.mode) {
      return;
    }
    this.syncFlags();
    if (r18 && (!this.loggedIn || !this.r18Allowed)) {
      this.queryRunner.invalidate();
      this.loading = false;
      this.retryReset = true;
      this.feedStatus = 'error';
      this.error = I18n.t('ranking_r18_need_login', '成人排行需要登录并在「设置 → 内容过滤」中手动开启 R-18 显示');
      this.items = [];
      return;
    }
    this.mode = value;
    this.syncBallFor(value);
    this.load(true);
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackground()
      Column() {
        if (this.feedStatus === 'loading' && this.items.length === 0) {
          StatusHint({ text: I18n.t('ranking_loading', '正在加载排行…'), loading: true })
        } else if (this.feedStatus === 'error') {
          StatusHint({
            text: this.error.length > 0 ? this.error : I18n.t('ranking_failed', '排行加载失败，请重试'),
            loading: false,
            onRetry: () => {
              this.load(this.retryReset);
            },
          })
        } else if (this.feedStatus === 'empty') {
          StatusHint({
            text: I18n.t('ranking_empty', '暂无排行内容'),
            loading: false,
            onRetry: () => {
              this.load(true);
            },
          })
        } else {
          Scroll() {
            // 内容超 GRID_MAX_WIDTH 时包裹一层居中容器：横屏/超宽屏下网格相对可见区居中，左右留白对称。
            Column() {
              Column({ space: 10 }) {
                IllustGrid({
                  items: this.items,
                  columns: AppState.get().columns,
                  heroTab: 'ranking',
                  onTap: (illust: Illust) => {
                    this.onOpen(new Route('detail', illust, undefined, undefined, undefined, heroIdFor('ranking', illust.id)));
                  },
                })
                Button(this.loading ? I18n.t('common_loading_more', '加载中…') : I18n.tf('ranking_next_page', '加载下一页（第 %d 页）', this.page + 1))
                  .fontSize(13)
                  .backgroundColor(Theme.glassStrong)
                  .fontColor(Theme.textPrimary)
                  .enabled(!this.loading)
                  .onClick(() => {
                    this.load(false);
                  })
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
  }
}
