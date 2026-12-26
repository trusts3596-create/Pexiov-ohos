import { image } from '@kit.ImageKit';
import { Radius } from '../common/Radius';
import { ImageLoader } from '../common/ImageLoader';
import { I18n } from '../common/I18n';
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

  /** 分组页面底色：sys.color.background_secondary（浅色灰白 / 深色黑），与圆角卡片分层。 */
  static get bgPage(): Resource {
    return $r('sys.color.background_secondary');
  }

  /** 分组页面上的圆角卡片：sys.color.comp_background_primary（浅色白 / 深色 #FF202224）。 */
  static get bgSurface(): Resource {
    return $r('sys.color.comp_background_primary');
  }

  /** 卡片内圆形头像 / 胶囊控件底：sys.color.comp_background_secondary（浅色 10% 墨 / 深色 10% 白）。 */
  static get bgControl(): Resource {
    return $r('sys.color.comp_background_secondary');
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
    // 与「我的」卡片表面同族：浅色白 / 深色 comp_background_primary 近似 #202224（65% 透明度）。
    return Theme.light ? '#A6FFFFFF' : '#A6202224';
  }

  /** Dock 边缘边界：压卡时收一点边（避免硬边），浅色半透明深边 / 暗色半透明亮边各降一档。 */
  static get dockBorder(): string {
    return Theme.light ? '#1F000000' : '#26FFFFFF';
  }

  static get dockBorderWidth(): number {
    return Theme.light ? 0.5 : 0.5;
  }

  /** Dock 选中滑块：官方语义中性高亮胶囊（历史 Side Rail 已弃用，仅保留胶囊样式）。 */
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
    // 顶栏 scrim 取页面底色（Theme.bgPage）同 RGB：浅色 #F2F3F5 / 深色 #000000，
    // 与透明状态栏露出的窗口底色（同 bgPage）完全同色，消除状态栏与顶栏之间的色带宽度的割裂。
    return Theme.light ? '#A6F2F3F5' : '#A6000000';
  }

  /** 顶栏下缘羽化渐变终点（同 RGB 全透明，实现自然渐隐过渡）。 */
  static get headerFade(): string {
    return Theme.light ? '#00F2F3F5' : '#00000000';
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
      .backgroundColor(Theme.bgPage)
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
      // 浅色下 COMPONENT_REGULAR 材质自带白色调，会在灰白页底上形成一条白带；
      // 浅色用纯 scrim（= 页底同色）保持与状态栏/页面底色无缝，深色保留实时模糊。
      .backgroundBlurStyle(Theme.isLight() ? BlurStyle.NONE : BlurStyle.COMPONENT_REGULAR, { adaptiveColor: AdaptiveColor.DEFAULT })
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
  /** 占位稳定：区分「加载中」与「加载失败」，已缓存（peek 命中）直接上屏不闪占位。 */
  @State coverState: string = 'loading';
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
      this.coverState = 'loaded';
      this.switchPin(url);
      return;
    }
    this.coverState = 'loading';
    ImageLoader.load(url).then((pm: image.PixelMap | undefined) => {
      if (token !== this.coverToken) {
        return;
      }
      if (pm !== undefined) {
        this.pixelMap = pm;
        this.coverState = 'loaded';
        this.switchPin(url);
      } else {
        // 加载失败：占位区切到「失败态 → 点一下重试」，与加载中区分。
        this.coverState = 'failed';
      }
    });
  }

  /** 失败态点一下重试：复用 loadCover 的同一入口（不增加请求次数上限，由 ImageLoader 退避限流兜底）。 */
  private retryCover(): void {
    if (this.coverState === 'failed') {
      this.loadCover();
    }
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

  /** 占位类型文案：走 I18n（插画 / 漫画 / 动图）。 */
  private typeLabelText(): string {
    if (this.illust.type === 1) {
      return I18n.t('type_manga', '漫画');
    }
    if (this.illust.type === 2) {
      return I18n.t('type_ugoira', '动图');
    }
    return I18n.t('type_illust', '插画');
  }

  private bookmarkLabel(): string {
    const n = this.illust.bookmarkCount;
    if (n >= 10000) {
      // 英文无「万」：用 k（10万 → 100k）；中文保持「x.x万」。
      return (Math.floor(n / 1000) / 10).toFixed(1) + (I18n.isEnglish() ? 'k' : '万');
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
        } else if (this.coverState === 'failed') {
          // 加载失败：与「加载中」区分的失败态；点一下重试（不跳详情，不改变卡片比例）。
          Column({ space: 4 }) {
            Text(I18n.t('error_image_load', '图片加载失败'))
              .fontSize(12)
              .fontColor(Theme.textSecondary)
            Text(I18n.t('error_image_retry', '点击重试'))
              .fontSize(11)
              .fontColor(Theme.accent)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor(Theme.placeholder)
          .onClick(() => {
            this.retryCover();
          })
        } else {
          // 加载中：占位稳定（按已知宽高比锁定尺寸），不提前显示失败文案。
          // 占位文案按 type 走多语言词条（共享层 typeLabel 是中文，英文框架下不能直接用）。
          Column() {
            Text(this.typeLabelText())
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

/** 内容区实际可用宽度（vp）：竖屏单态下即整窗宽（横屏 Side Rail 已下线，不再扣侧栏槽宽）。 */
export function gridContentWidth(): number {
  const w = AppStorage.get<number>('windowWidthVp');
  if (w === undefined || w <= 0) {
    return 0;
  }
  return w;
}

/** 断点联动的页边距与网格间距：≥840vp 24vp，≥1200vp 32vp（按内容区宽度判定）。 */
export function gridMargin(): number {
  const w = gridContentWidth();
  if (w <= 0) {
    return GRID_MARGIN;
  }
  if (w >= 1200) {
    return 32;
  }
  return w >= 840 ? 24 : GRID_MARGIN;
}

export function gridGap(): number {
  const w = gridContentWidth();
  if (w <= 0) {
    return GRID_GAP;
  }
  if (w >= 1200) {
    return 32;
  }
  return w >= 840 ? 24 : GRID_GAP;
}

/** 竖屏单态列数：保持用户设置（设置页可调 1–5 列），不再随横屏断点展开。 */
export function gridColumns(base: number): number {
  return base;
}

/** 纯函数版列数：保留签名供 IllustGrid 传入 @StorageProp，竖屏单态恒返回用户基准列数。 */
export function gridColumnsFor(base: number, winWidth: number, insetLeft: number): number {
  return base;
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

  /** 列数：竖屏单态下保持用户设置（1–5 列）。 */
  private effectiveColumns(): number {
    return Math.max(1, this.columns);
  }

  /** 行/列间距：竖屏固定 GRID_GAP（不再按横屏/超宽屏断点展开）。 */
  private gap(): number {
    return GRID_GAP;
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
    Column({ space: this.gap() }) {
      ForEach(this.rows(), (row: Illust[], rowIndex: number) => {
        Row({ space: this.gap() }) {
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
        Button(I18n.t('common_retry', '重试'))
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
