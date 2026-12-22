import { AppState } from '../common/AppState';
import { Radius } from '../common/Radius';
import { Illust } from '../common/Types';
import { Route } from '../common/Router';
import { heroIdFor } from '../common/Hero';
import { Haptics } from '../common/Haptics';
import { PixivService } from '../services/PixivService';
import { AuthService } from '../services/AuthService';
import { GRID_MAX_WIDTH, GlassBackground, GlassHeader, gridMargin, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { Icon, ICON_REFRESH } from '../components/Icon';
import { SEGMENT_SCALE_IDLE, SEGMENT_SWITCH_CURVE, SEGMENT_SWITCH_MS } from '../common/SegmentMotion';
import { Motion } from '../common/Motion';
import { dockBlurScale, dockBlurStyle, dockScrimFor, normalizeDockBlurMode } from '../common/DockBlur';

interface RankingChip {
  value: string;
  label: string;
  r18: boolean;
}

const CHIPS: RankingChip[] = [
  { value: 'daily', label: '日排行', r18: false },
  { value: 'weekly', label: '周排行', r18: false },
  { value: 'monthly', label: '月排行', r18: false },
  { value: 'rookie', label: '新人', r18: false },
  { value: 'original', label: '原创', r18: false },
  { value: 'male', label: '男性向', r18: false },
  { value: 'female', label: '女性向', r18: false },
  { value: 'daily_r18', label: 'R-18 日', r18: true },
  { value: 'weekly_r18', label: 'R-18 周', r18: true },
  { value: 'male_r18', label: 'R-18 男性向', r18: true },
  { value: 'female_r18', label: 'R-18 女性向', r18: true },
];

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
  @State loggedIn: boolean = false;
  @State r18Allowed: boolean = false;
  @State headerH: number = 44;
  @State ballX: number = 0;
  @State ballW: number = 40;
  @StorageProp('dockBlurMode') dockBlurMode: string = 'balanced';
  @StorageProp('ambientDock') ambientDock: number = 1;
  @StorageProp('ambientLevel') ambientLevel: number = 1;
  @StorageProp('ambientBlend') ambientBlend: number = 0.5;
  private loadToken: number = 0;
  private chipCenters: Map<string, Array<number>> = new Map<string, Array<number>>();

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
    this.ballX = measure[0];
    this.ballW = Math.max(measure[1] + 6, 40);
  }

  /** 断点切换后重置顶栏实测高度，等待新宽度下 GlassHeader 重新测量，清除横屏残留留白。 */
  onWindowWidthChanged(): void {
    this.headerH = 44;
  }

  @Builder
  headerBar() {
    // 紧凑单行：标题 + 横向滚动分类条 + 刷新，压缩顶栏高度让首屏多显示一行卡片。
    Row() {
      Text('排行')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.textPrimary)
      Scroll() {
        Stack({ alignContent: Alignment.Start }) {
          // 小光球微高光跟随层：随胶囊宽度的发光底垫，外溢辉光形成跟随高光；纯装饰禁命中。
          Column()
            .width(this.ballW)
            .height(24)
            .borderRadius(12)
            .backgroundColor(Theme.haloRing)
            .shadow({ radius: 12, color: Theme.haloGlow, offsetX: 0, offsetY: 0 })
            .translate({ x: this.ballX - this.ballW / 2, y: 0 })
            .animation({ duration: SEGMENT_SWITCH_MS, curve: SEGMENT_SWITCH_CURVE })
            .hitTestBehavior(HitTestMode.None)

          Row({ space: 6 }) {
            ForEach(CHIPS, (chip: RankingChip) => {
              Text(chip.label)
                .fontSize(12)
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
                    this.ballX = center;
                    this.ballW = Math.max(Number(newValue.width) + 6, 40);
                  }
                })
                .onClick(() => {
                  this.selectMode(chip.value, chip.r18);
                })
            }, (chip: RankingChip) => chip.value)
          }
          .padding({ left: 2, right: 2 })
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Start)
      .layoutWeight(1)
      .padding({ left: 4, right: 4, top: 3, bottom: 3 })
      .borderRadius(Radius.capsule)
      .border({ width: 1, color: Theme.cardBorder })
      .backgroundBlurStyle(this.boardBlurStyle(), { adaptiveColor: AdaptiveColor.DEFAULT, scale: this.boardBlurScale() })
      .backgroundColor(this.boardScrim())
      .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })
      .margin({ left: 10, right: 14 })
      Row({ space: 3 }) {
        Icon({ name: ICON_REFRESH, iconSize: 14, color: Theme.accent })
        Text('刷新')
          .fontSize(12)
          .fontColor(Theme.accent)
      }
      .padding({ left: 6, right: 4, top: 4, bottom: 4 })
      .onClick(() => {
        Haptics.light();
        this.load(true);
      })
    }
    .width('100%')
    .padding({ left: gridMargin(), right: gridMargin(), top: 8, bottom: 4 })
  }

  aboutToAppear(): void {
    this.syncFlags();
    this.load(true);
  }

  private syncFlags(): void {
    this.loggedIn = AuthService.loggedIn;
    this.r18Allowed = AppState.get().r18;
  }

  async load(reset: boolean): Promise<void> {
    this.syncFlags();
    const token = ++this.loadToken;
    const modeAt = this.mode;
    const pageAt = reset ? 1 : this.page;
    this.loading = true;
    this.error = '';
    if (reset) {
      this.page = 1;
    }
    try {
      const list = await PixivService.ranking(modeAt, pageAt, '');
      if (token !== this.loadToken) {
        return;
      }
      if (list.length === 0 && PixivService.lastError.length > 0) {
        this.error = PixivService.lastError;
        if (reset) {
          this.items = [];
        }
      } else if (reset) {
        // 切换分段时保留旧列表节点直到新数据到达，避免整页列表销毁重建。
        this.items = list;
      } else {
        const known = new Set<number>(this.items.map((i: Illust) => i.id));
        const merged: Illust[] = this.items.slice();
        list.forEach((item: Illust) => {
          if (!known.has(item.id)) {
            merged.push(item);
            known.add(item.id);
          }
        });
        this.items = merged;
      }
    } catch (e) {
      if (token === this.loadToken) {
        this.error = '排行加载失败，请重试';
        if (reset) {
          this.items = [];
        }
      }
    } finally {
      if (token === this.loadToken) {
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
      this.error = '成人排行需要登录并在「设置 → 内容过滤」中手动开启 R-18 显示';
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
        if (this.loading && this.items.length === 0) {
          StatusHint({ text: '正在加载排行…', loading: true })
        } else if (this.error.length > 0 && this.items.length === 0) {
          StatusHint({
            text: this.error,
            loading: false,
            onRetry: () => {
              this.load(true);
            },
          })
        } else if (this.items.length === 0) {
          StatusHint({
            text: '暂无排行内容',
            loading: false,
            onRetry: () => {
              this.load(true);
            },
          })
        } else {
          Scroll() {
            Column({ space: 10 }) {
              IllustGrid({
                items: this.items,
                columns: AppState.get().columns,
                heroTab: 'ranking',
                onTap: (illust: Illust) => {
                  this.onOpen(new Route('detail', illust, undefined, undefined, undefined, heroIdFor('ranking', illust.id)));
                },
              })
              Button(this.loading ? '加载中…' : '加载下一页（第 ' + (this.page + 1) + ' 页）')
                .fontSize(13)
                .backgroundColor(Theme.glassStrong)
                .fontColor(Theme.textPrimary)
                .enabled(!this.loading)
                .onClick(() => {
                  this.page++;
                  this.load(false);
                })
            }
            .padding({ left: gridMargin(), right: gridMargin(), top: this.headerH + 10, bottom: dockContentInset(this.bottomIndicatorHeight) })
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
          .onReachStart(() => {
            DockMotion.revealDock();
          })
        }
      }
      .width('100%')
      .height('100%')
    GlassHeader({
      onHeight: (h: number) => {
        this.headerH = h;
      },
    }) {
      this.headerBar()
    }
  }
  .width('100%')
  .height('100%')
  }
}
