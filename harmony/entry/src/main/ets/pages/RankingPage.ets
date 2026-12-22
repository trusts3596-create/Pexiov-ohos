import { AppState } from '../common/AppState';
import { Radius } from '../common/Radius';
import { Illust } from '../common/Types';
import { Route } from '../common/Router';
import { heroIdFor } from '../common/Hero';
import { Haptics } from '../common/Haptics';
import { PixivService } from '../services/PixivService';
import { AuthService } from '../services/AuthService';
import { GRID_MAX_WIDTH, GlassBackground, gridColumns, gridMargin, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { Icon, ICON_REFRESH } from '../components/Icon';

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
  @StorageProp('windowWidthVp') windowWidthVp: number = 0;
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

  /** 横屏/宽屏（≥600vp）：顶栏悬浮模糊，列表首屏加顶部留白避免遮挡第一排。 */
  private wideHeader(): boolean {
    return this.windowWidthVp >= 600;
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
        Row({ space: 6 }) {
          ForEach(CHIPS, (chip: RankingChip) => {
            Text(chip.label)
              .fontSize(12)
              .fontColor(this.mode === chip.value ? Theme.textContrary : (chip.r18 && !this.r18Allowed ? Theme.textMuted : Theme.textSecondary))
              .backgroundColor(this.mode === chip.value ? Theme.accentStrong : Theme.glass)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(Radius.capsule)
              .border({ width: 1, color: Theme.glassBorder })
              .onClick(() => {
                this.selectMode(chip.value, chip.r18);
              })
          }, (chip: RankingChip) => chip.value)
        }
        .padding({ left: 2, right: 2 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Start)
      .layoutWeight(1)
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
    this.syncFlags();
    this.load(true);
  }

  private syncFlags(): void {
    this.loggedIn = AuthService.loggedIn;
    this.r18Allowed = AppState.get().r18;
  }

  async load(reset: boolean): Promise<void> {
    this.syncFlags();
    this.loading = true;
    this.error = '';
    if (reset) {
      this.page = 1;
      this.items = [];
    }
    try {
      const list = await PixivService.ranking(this.mode, this.page, '');
      if (list.length === 0 && PixivService.lastError.length > 0) {
        this.error = PixivService.lastError;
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
    } finally {
      this.loading = false;
    }
  }

  private selectMode(value: string, r18: boolean): void {
    this.syncFlags();
    if (r18 && (!this.loggedIn || !this.r18Allowed)) {
      this.error = '成人排行需要登录并在「设置 → 内容过滤」中手动开启 R-18 显示';
      this.items = [];
      return;
    }
    this.mode = value;
    this.load(true);
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackground()
      Column() {
        if (!this.wideHeader()) {
          this.headerBar()
        }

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
                columns: gridColumns(AppState.get().columns),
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
  }
}
