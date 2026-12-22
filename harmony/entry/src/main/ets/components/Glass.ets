import { image } from '@kit.ImageKit';
import { Radius } from '../common/Radius';
import { ImageLoader } from '../common/ImageLoader';
import { Illust } from '../common/Types';
import { Icon, ICON_FAVORITES, ICON_PLAY } from './Icon';
import { HeroAnchor, heroIdFor } from '../common/Hero';

/**
 * HarmonyOS NEXT style design tokens (pure OHOS dark palette; paired light palette for the theme
 * switch). Hierarchy comes from surface elevation steps (bgPrimary → bgCard → bgElevated) and
 * 0.5vp hairline dividers — no 1px grey borders on cards, no blue-grey background, no gradients
 * on brand accents.
 */
export class Theme {
  private static light: boolean = false;

  static setLight(light: boolean): void {
    Theme.light = light;
  }

  static isLight(): boolean {
    return Theme.light;
  }

  // ---- Official system color resources (auto dark/light via application colorMode) ----

  /** Page background: sys.color.ohos_id_color_background (pure black in dark mode). */
  static get bgPrimary(): Resource {
    return $r('sys.color.ohos_id_color_background');
  }

  static get bgTop(): Resource {
    return Theme.bgPrimary;
  }

  static get bgBottom(): Resource {
    return Theme.bgPrimary;
  }

  /** Grouped card surface: sys.color.ohos_id_color_card_bg. */
  static get bgCard(): Resource {
    return $r('sys.color.ohos_id_color_card_bg');
  }

  /** Elevated / secondary controls: sys.color.ohos_id_color_component_normal. */
  static get bgElevated(): Resource {
    return $r('sys.color.ohos_id_color_component_normal');
  }

  /** In-group hairline divider: sys.color.ohos_id_color_list_separator. */
  static get divider(): Resource {
    return $r('sys.color.ohos_id_color_list_separator');
  }

  /** Legacy surface aliases mapped to the official elevation colors. */
  static get glass(): Resource {
    return Theme.bgCard;
  }

  static get glassStrong(): Resource {
    return Theme.bgElevated;
  }

  /** Old 1px border token retired: transparent placeholder for legacy border modifiers. */
  static get glassBorder(): string {
    return '#00000000';
  }

  /** Brand accent: sys.color.ohos_id_color_emphasize (HarmonyOS blue). */
  static get accent(): Resource {
    return $r('sys.color.ohos_id_color_emphasize');
  }

  static get accentStrong(): Resource {
    return Theme.accent;
  }

  /** Heart / like counter accent: sys.color.ohos_id_color_alert. */
  static get accent2(): Resource {
    return $r('sys.color.ohos_id_color_alert');
  }

  static get textPrimary(): Resource {
    return $r('sys.color.ohos_id_color_text_primary');
  }

  static get textSecondary(): Resource {
    return $r('sys.color.ohos_id_color_text_secondary');
  }

  static get textMuted(): Resource {
    return $r('sys.color.ohos_id_color_text_tertiary');
  }

  /** Contrary text color for content on colored (accent) surfaces. */
  static get textContrary(): Resource {
    return $r('sys.color.ohos_id_color_text_primary_contrary');
  }

  /** Warning / destructive action: sys.color.ohos_id_color_warning. */
  static get danger(): Resource {
    return $r('sys.color.ohos_id_color_warning');
  }

  /** Success / connected state: sys.color.ohos_id_color_connected. */
  static get success(): Resource {
    return $r('sys.color.ohos_id_color_connected');
  }

  /** Modal scrim (API has no system scrim token; semi-transparent mask is kept hardcoded). */
  static get scrim(): string {
    return Theme.light ? '#66000000' : '#99000000';
  }

  /** 导航高亮底：使用官方语义组件底色（中性胶囊，消除灰紫色块），选中项文字/图标仍用 Theme.accent。 */
  static get navHighlight(): ResourceColor {
    return Theme.bgElevated;
  }

  /** Dock 轻量同色系兜底：与页面底色一致（浅白/暗黑）的低不透明度着色，配合官方 backgroundBlurStyle。 */
  static get dockScrim(): string {
    return Theme.light ? '#A6FFFFFF' : '#A6000000';
  }

  /** Dock 边缘边界：高光渐变之外的极细轮廓线（浅色半透明深边，暗色半透明亮边）。 */
  static get dockBorder(): string {
    return Theme.light ? '#29000000' : '#33FFFFFF';
  }

  static get dockBorderWidth(): number {
    return Theme.light ? 0.75 : 0.5;
  }

  /** Dock 选中滑块：与 Side Rail 一致的官方语义中性高亮胶囊。 */
  static get dockSlider(): ResourceColor {
    return this.navHighlight;
  }

  /** Dock 阴影：低不透明度漫反射，解决浅色背景下胶囊与底板粘连。 */
  static get dockShadow(): string {
    return Theme.light ? '#1F000000' : '#59000000';
  }

  /** 浅色卡片底板极淡描边（强化在浅色背景上的分层；暗色透明不生效）。 */
  static get cardBorder(): string {
    return Theme.light ? '#1A000000' : '#00000000';
  }

  /** 插画圆角容器极轻描边：浅色下 1vp 防止白底插画与浅底融合导致圆角“消失”，暗色透明。 */
  static get mediaBorder(): string {
    return Theme.light ? '#33000000' : '#00000000';
  }

  static get mediaBorderWidth(): number {
    return Theme.light ? 1 : 0;
  }

  /** 顶栏材质兜底色：与页面底色同色系（浅白/暗黑）的低不透明度着色，消除顶栏与内容色差。 */
  static get headerScrim(): string {
    return Theme.light ? '#A6FFFFFF' : '#A6000000';
  }

  /** 顶栏下缘羽化渐变终点（同 RGB 全透明，实现自然渐隐过渡）。 */
  static get headerFade(): string {
    return Theme.light ? '#00FFFFFF' : '#00000000';
  }

  /** 交互光圈：极轻品牌色描边（仅边缘 1vp，不盖字/图标）。 */
  static get haloRing(): string {
    return Theme.light ? '#4D007DFF' : '#59007DFF';
  }

  /** 交互光圈外缘辉光（0 偏移 shadow 用色，低透明度避免与 Dock 兜底色断层）。 */
  static get haloGlow(): string {
    return Theme.light ? '#26007DFF' : '#33007DFF';
  }

  static get panel(): Resource {
    return Theme.bgCard;
  }

  static get placeholder(): Resource {
    return Theme.bgElevated;
  }

  static get readerBg(): Resource {
    return Theme.bgPrimary;
  }
}

@Component
export struct GlassBackground {
  build() {
    Column()
      .width('100%')
      .height('100%')
      .backgroundColor(Theme.bgPrimary)
      // Extend the page background into the system status bar / gesture-navigation areas
      // (immersive layout); layout of interactive content stays inside the safe area.
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}

/**
 * 共享顶栏材质壳层（竖屏/横屏统一）：官方 backgroundBlurStyle 实时模糊 + 轻量兜底色 +
 * 14vp 下缘羽化渐隐。非按钮区域 hitTestBehavior(Transparent) 放行下方列表滚动与点击。
 */
@Component
export struct GlassHeader {
  @BuilderParam content: () => void = this.empty;
  onHeight: (height: number) => void = () => {
  };

  @Builder
  empty() {
  }

  build() {
    Column() {
      Column() {
        this.content()
      }
      .width('100%')
      .backgroundBlurStyle(BlurStyle.COMPONENT_REGULAR, { adaptiveColor: AdaptiveColor.DEFAULT })
      .backgroundColor(Theme.headerScrim)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .hitTestBehavior(HitTestMode.Transparent)
      Row()
        .width('100%')
        .height(14)
        .linearGradient({ angle: 180, colors: [[Theme.headerScrim, 0], [Theme.headerFade, 1]] })
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .position({ x: 0, y: 0 })
    .onAreaChange((oldValue: Area, newValue: Area) => {
      this.onHeight(Number(newValue.height));
    })
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/** 作品卡片：等比封面 + 标题 + 收藏数 + 分级/多页角标。 */
@Component
export struct IllustCard {
  illust: Illust = {
    rank: 0,
    id: 0,
    title: '',
    userName: '',
    userId: 0,
    tags: [],
    width: 0,
    height: 0,
    viewCount: 0,
    thumbUrl: '',
    bookmarkCount: 0,
    type: 0,
    pageCount: 1,
    likeCount: 0,
    createDate: '',
    xRestrict: 0,
    aiType: 0,
    comment: '',
    seriesId: 0,
    seriesTitle: '',
    seriesOrder: 0,
    seriesPrevId: 0,
    seriesNextId: 0,
    typeLabel: '插画',
    coverUrl: '',
    masterUrl: '',
    ratingLabel: null,
    pageLabel: null,
    createDateLabel: '',
    isManga: false,
    isUgoira: false,
    pageUrls: [],
    tagTranslations: {},
  };
  onTap: (illust: Illust) => void = () => {
  };
  onLongPress: (illust: Illust) => void = () => {
  };
  /** 行内统一封面比例（0 表示按作品自身比例）。 */
  coverRatioOverride: number = 0;
  /** 共享元素锚点 ID（由网格按 tab 前缀生成）；空串表示不参与转场。 */
  heroId: string = '';
  @StorageProp('heroActive') heroActive: number = 0;
  @StorageProp('windowHeightVp') windowHeightVp: number = 800;
  @State pixelMap: image.PixelMap | undefined = undefined;
  private pinnedUrl: string = '';
  private coverToken: number = 0;

  aboutToAppear(): void {
    this.loadCover();
    HeroAnchor.enterSource(this.heroId);
  }

  aboutToDisappear(): void {
    this.coverToken++;
    this.switchPin('');
    HeroAnchor.leaveSource(this.heroId);
  }

  private geoId(): string {
    return this.heroId.length > 0 ? this.heroId : 'card_solo_' + this.illust.id;
  }

  /** 列表封面固定使用缩略图键（coverUrl/thumbUrl），与详情/看图的高清 masterUrl 隔离。 */
  private coverUrlKey(): string {
    return this.illust.coverUrl.length > 0 ? this.illust.coverUrl : this.illust.thumbUrl;
  }

  private switchPin(url: string): void {
    if (url === this.pinnedUrl) {
      return;
    }
    if (url.length > 0) {
      ImageLoader.pin(url);
    }
    const old = this.pinnedUrl;
    this.pinnedUrl = url;
    if (old.length > 0) {
      ImageLoader.unpin(old);
    }
  }

  private loadCover(): void {
    const url = this.coverUrlKey();
    if (url.length === 0) {
      return;
    }
    const token = ++this.coverToken;
    // 返回过渡期同步命中内存缓存，禁止闪回空占位或等待异步重载。
    const cached = ImageLoader.peek(url);
    if (cached !== undefined) {
      this.pixelMap = cached;
      this.switchPin(url);
      return;
    }
    ImageLoader.load(url).then((pm: image.PixelMap | undefined) => {
      if (token !== this.coverToken) {
        return;
      }
      if (pm !== undefined) {
        this.pixelMap = pm;
        this.switchPin(url);
      }
    });
  }

  private coverRatio(): number {
    if (this.coverRatioOverride > 0) {
      return this.coverRatioOverride;
    }
    if (this.illust.width > 0 && this.illust.height > 0) {
      return Math.max(0.55, Math.min(1.6, this.illust.width / this.illust.height));
    }
    return 0.72;
  }

  private bookmarkLabel(): string {
    const n = this.illust.bookmarkCount;
    if (n >= 10000) {
      return (Math.floor(n / 1000) / 10).toFixed(1) + '万';
    }
    return '' + n;
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.pixelMap !== undefined) {
          Image(this.pixelMap)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Cover)
        } else {
          Column() {
            Text(this.illust.typeLabel)
              .fontSize(12)
              .fontColor(Theme.textMuted)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor(Theme.placeholder)
        }

        // 底部轻量暗角：浅色插画上提升角标/播放符号对比度（渐变遮罩为必要硬编码）。
        Column()
          .width('100%')
          .height('100%')
          .linearGradient({
            angle: 180,
            colors: [['#00000000', 0.6], ['#59000000', 1.0]],
          })
          .opacity(this.heroActive > 0 ? 0 : 1)
          .hitTestBehavior(HitTestMode.None)

        Row({ space: 4 }) {
          if (this.illust.ratingLabel !== null) {
            Text(this.illust.ratingLabel)
              .fontSize(9)
              .fontColor(Color.White)
              .backgroundColor('#CCFF5C7A')
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(Radius.badge)
          }
          if (this.illust.pageLabel !== null) {
            Text(this.illust.pageLabel)
              .fontSize(9)
              .fontColor(Color.White)
              .backgroundColor('#99000000')
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(Radius.badge)
          }
          if (this.illust.aiType === 2) {
            Text('AI')
              .fontSize(9)
              .fontColor(Color.White)
              .backgroundColor('#99B07CFF')
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(Radius.badge)
          }
        }
        .padding(8)
        .opacity(this.heroActive > 0 ? 0 : 1)

        if (this.illust.isUgoira) {
          Icon({ name: ICON_PLAY, iconSize: 26, color: '#E6FFFFFF' })
            .margin({ top: 46 })
        }

        // 顶层描边覆盖层：容器 border 会被 100% 满铺 Image 盖住，必须画在子节点之上。
        Column()
          .width('100%')
          .height('100%')
          .borderRadius(Radius.medium)
          .border({ width: Theme.mediaBorderWidth, color: Theme.mediaBorder })
          .hitTestBehavior(HitTestMode.None)
      }
      .width('100%')
      // 封面高度由 Stack 自身 aspectRatio 定死（不再叠 maxHeight：封顶会触发百分比子节点
      // 重新解析，使 Image 在横屏被 Contain 式内缩露出两侧灰底）。
      .aspectRatio(this.coverRatio())
      .borderRadius(Radius.medium)
      .clip(true)

      Column({ space: 2 }) {
        Text(this.illust.title)
          .fontSize(13)
          .fontColor(Theme.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Row() {
          Text(this.illust.userName)
            .fontSize(11)
            .fontColor(Theme.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Row({ space: 3 }) {
            Icon({ name: ICON_FAVORITES, iconSize: 11, color: Theme.accent2 })
            Text(this.bookmarkLabel())
              .fontSize(11)
              .fontColor(Theme.accent2)
          }
        }
        .width('100%')
      }
      .padding({ left: 10, right: 10, top: 6, bottom: 8 })
      .width('100%')
    }
    .width('100%')
    .backgroundColor(Theme.glass)
    .borderRadius(Radius.medium)
    .border({ width: 0.5, color: Theme.cardBorder })
    .clip(true)
    .onClick(() => {
      this.onTap(this.illust);
    })
    .onVisibleAreaChange([0.0], (isVisible: boolean, currentRatio: number) => {
      if (this.heroId.length > 0) {
        HeroAnchor.setSourceVisible(this.heroId, isVisible && currentRatio > 0.02);
      }
    })
    .gesture(
      LongPressGesture({ repeat: false })
        .onAction(() => {
          this.onLongPress(this.illust);
        }),
    )
  }
}

/** 统一卡片网格度量：页面左右边距与行/列间距（vp）。 */
export const GRID_MARGIN: number = 16;
export const GRID_GAP: number = 16;

/** 超宽屏内容最大宽度：超出后网格居中留白，避免卡片被拉长变形或两侧空洞。 */
export const GRID_MAX_WIDTH: number = 1280;

/** 断点联动的页边距与网格间距：≥840vp 24vp，≥1200vp 32vp，超宽内容受 GRID_MAX_WIDTH 约束居中。 */
export function gridMargin(): number {
  const w = AppStorage.get<number>('windowWidthVp');
  if (w === undefined) {
    return GRID_MARGIN;
  }
  if (w >= 1200) {
    return 32;
  }
  return w >= 840 ? 24 : GRID_MARGIN;
}

export function gridGap(): number {
  const w = AppStorage.get<number>('windowWidthVp');
  if (w === undefined) {
    return GRID_GAP;
  }
  if (w >= 1200) {
    return 32;
  }
  return w >= 840 ? 24 : GRID_GAP;
}

/** 横屏/宽屏断点列数：对齐官方 GridRow 默认断点 ["320vp","600vp","840vp"]（WindowSize 参考）。
 * sm(<600) 保持用户设置；md(600–840，折叠展开) ≥3 列；lg/xl(≥840) 高视口（平板）≥4 列，
 * 矮视口（手机横屏，高<500vp）保持 3 列保证可读性；上限 4。 */
export function gridColumns(base: number): number {
  const w = AppStorage.get<number>('windowWidthVp');
  const h = AppStorage.get<number>('windowHeightVp');
  const width = w === undefined ? 0 : w;
  if (width <= 0 || width < 600) {
    return base;
  }
  const margin = gridMargin();
  const gap = gridGap();
  const rail = width >= 600 ? 72 : 0;
  const avail = Math.max(width - rail - margin * 2, 0);
  // 目标卡片最小宽约 195vp，按容器可用宽度自适应多列；宽屏（可用宽 ≥760vp）4 列起步，上限 6。
  const fit = Math.floor((avail + gap) / (195 + gap));
  const floorCols = avail >= 760 ? 4 : 3;
  return Math.max(base, floorCols, Math.min(fit, 6));
}

/** 网格内容底部避让单一来源：Dock 高 60 + 悬浮间距 max(ind-8,12) + 12 呼吸间隙。 */
export function dockContentInset(bottomIndicatorHeight: number): number {
  return 72 + Math.max(bottomIndicatorHeight - 8, 12);
}

/** 等高网格（按 columns 分行，保持稳定布局与滚动性能）。 */
@Component
export struct IllustGrid {
  items: Illust[] = [];
  /** 用户设置的基准列数（未按断点展开）；断点展开统一由 effectiveColumns() 按当前窗口宽实时计算。 */
  @Prop columns: number = 2;
  /** 来源板块标识（recommend/ranking/favorites/search），用于生成带前缀的共享元素 ID。 */
  heroTab: string = '';
  @StorageProp('windowWidthVp') windowWidthVp: number = 0;
  onTap: (illust: Illust) => void = () => {
  };
  onLongPress: (illust: Illust) => void = () => {
  };

  /** 列数：始终按当前窗口宽重新解析（旋转/跨断点后不会沿用旧列数导致少条目被撑成巨图）。 */
  private effectiveColumns(): number {
    return gridColumns(Math.max(1, this.columns));
  }

  private rows(): Illust[][] {
    const cols = Math.max(1, this.effectiveColumns());
    const out: Illust[][] = [];
    let i = 0;
    while (i < this.items.length) {
      out.push(this.items.slice(i, i + cols));
      i += cols;
    }
    return out;
  }

  private placeholders(count: number): number[] {
    const out: number[] = [];
    for (let i = 0; i < count; i++) {
      out.push(i);
    }
    return out;
  }

  private itemRatio(item: Illust): number {
    if (item.width > 0 && item.height > 0) {
      return Math.max(0.55, Math.min(1.6, item.width / item.height));
    }
    return 0.72;
  }

  /** 行内取最窄（最高）比例并收敛到 0.66–1.45，使同行卡片封面等高、文字基线对齐。 */
  private rowRatio(row: Illust[]): number {
    let r = 1.6;
    for (const item of row) {
      r = Math.min(r, this.itemRatio(item));
    }
    return Math.max(0.66, Math.min(1.45, r));
  }

  build() {
    Column({ space: this.windowWidthVp >= 1200 ? 32 : (this.windowWidthVp >= 840 ? 24 : GRID_GAP) }) {
      ForEach(this.rows(), (row: Illust[], rowIndex: number) => {
        Row({ space: this.windowWidthVp >= 1200 ? 32 : (this.windowWidthVp >= 840 ? 24 : GRID_GAP) }) {
          ForEach(row, (item: Illust) => {
            Column() {
              IllustCard({
                illust: item,
                coverRatioOverride: this.rowRatio(row),
                heroId: this.heroTab.length > 0 ? heroIdFor(this.heroTab, item.id) : '',
                onTap: this.onTap,
                onLongPress: this.onLongPress,
              })
            }
            .layoutWeight(1)
          }, (item: Illust) => '' + item.id + '_' + item.rank)
          ForEach(this.placeholders(Math.max(1, this.effectiveColumns()) - row.length), (idx: number) => {
            Column().layoutWeight(1)
          }, (idx: number) => 'placeholder_' + rowIndex + '_' + idx)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (row: Illust[], rowIndex: number) => 'row_' + rowIndex + '_' + (row.length > 0 ? row[0].id : 0) + '_' + row.length)
    }
    .width('100%')
  }
}

/** 空态 / 加载 / 错误提示条。 */
@Component
export struct StatusHint {
  text: string = '';
  loading: boolean = false;
  onRetry: () => void = () => {
  };

  build() {
    Column({ space: 8 }) {
      if (this.loading) {
        LoadingProgress()
          .width(28)
          .height(28)
          .color(Theme.accent)
      }
      Text(this.text)
        .fontSize(13)
        .fontColor(Theme.textSecondary)
        .textAlign(TextAlign.Center)
        .lineHeight(20)
      if (!this.loading && this.text.length > 0) {
        Button('重试')
          .fontSize(12)
          .height(30)
          .backgroundColor(Theme.glassStrong)
          .fontColor(Theme.textPrimary)
          .onClick(() => this.onRetry())
      }
    }
    .width('100%')
    .padding({ top: 28, bottom: 28, left: 24, right: 24 })
  }
}
