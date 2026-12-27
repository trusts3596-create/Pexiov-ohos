import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';
import { ItemRestriction, SegmentButton, SegmentButtonOptions, SegmentButtonTextItem } from '@kit.ArkUI';
import { Radius } from '../common/Radius';
import { AppState } from '../common/AppState';
import { Illust, Novel, PixivUser } from '../common/Types';
import { Route } from '../common/Router';
import { heroIdFor } from '../common/Hero';
import { NavManager } from '../common/NavManager';
import { Motion } from '../common/Motion';
import { dockBlurScale, dockBlurStyle, dockScrimFor, dockSurfaceFor, normalizeDockBlurMode } from '../common/DockBlur';
import { PixivService } from '../services/PixivService';
import { TOP_INSET_FALLBACK_VP } from '../common/WindowSafeArea';
import { FeedFetchResult, FeedQueryRunner, FeedRunOutcome, FeedStatus, nextFeedNonce, QuerySpec } from '../services/FeedQuery';
import { RecommendedTagItem, TagWallService } from '../services/TagWallService';
import { core } from '../common/Bridge';
import { GRID_MAX_WIDTH, GlassBackground, gridMargin, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import {
  Icon,
  ICON_CLOSE,
  ICON_EXPAND_LESS,
  ICON_EXPAND_MORE,
  ICON_FILTER,
  ICON_FORWARD,
} from '../components/Icon';
import { ImageLoader } from '../common/ImageLoader';
import { I18n } from '../common/I18n';
import { Prefill, PrefillItem } from '../common/Prefill';
import { image } from '@kit.ImageKit';

const CATEGORIES: string[] = ['works', 'users', 'novels'];

interface SuggestionItem {
  label: string;
  query: string;
  hint: string;
}

/** 搜索页二级状态（编辑态 / 结果页 / 浏览态）统一短程转场：200ms + EaseOut（官方 180–220ms 区间）。 */
const SEARCH_TRANSITION_MS: number = 200;
const TAGS_COLLAPSED: number = 4;
const TAGS_EXPANDED: number = 8;

// Mirrors SearchRules.BOOKMARK_LEVELS / SearchRules.bookmarkLabel in the shared Kotlin layer.
const BOOKMARK_LEVELS: number[] = [0, 250, 500, 1000, 5000, 10000, 50000, 100000];
const VIEW_LEVELS: number[] = [0, 1000, 5000, 10000];

@Component
struct UserRow {
  user: PixivUser = { userId: 0, name: '', avatarUrl: '', profileUrl: '' };
  onTap: (user: PixivUser) => void = () => {
  };
  @State avatar: image.PixelMap | undefined = undefined;
  private pinnedUrl: string = '';
  private active: boolean = true;

  aboutToAppear(): void {
    this.active = true;
    const url = this.user.avatarUrl;
    if (url.length > 0) {
      const cached = ImageLoader.peek(url);
      if (cached !== undefined) {
        this.avatar = cached;
        this.switchPin(url);
        return;
      }
      ImageLoader.load(url).then((pm: image.PixelMap | undefined) => {
        if (pm !== undefined && this.active) {
          this.avatar = pm;
          this.switchPin(url);
        }
      });
    }
  }

  aboutToDisappear(): void {
    this.active = false;
    this.switchPin('');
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

  build() {
    Row({ space: 12 }) {
      if (this.avatar !== undefined) {
        Image(this.avatar).width(44).height(44).borderRadius(Radius.circle).objectFit(ImageFit.Cover)
      } else {
        Column() { Text('画').fontSize(12).fontColor(Theme.textSecondary) }
          .width(44).height(44).borderRadius(Radius.circle).backgroundColor(Theme.glassStrong).justifyContent(FlexAlign.Center)
      }
      Column({ space: 2 }) {
        Text(this.user.name).fontSize(15).fontColor(Theme.textPrimary)
        Text('UID ' + this.user.userId).fontSize(11).fontColor(Theme.textSecondary)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Icon({ name: ICON_FORWARD, iconSize: 18, color: Theme.textMuted })
    }
    .width('100%')
    .padding(12)
    .borderRadius(Radius.medium)
    .backgroundColor(Theme.glass)
    .border({ width: 1, color: Theme.glassBorder })
    .onClick(() => {
      this.onTap(this.user);
    })
  }
}

@Component
struct NovelRow {
  novel: Novel = {
    id: 0, title: '', userName: '', userId: 0, description: '', tags: [], textCount: 0, bookmarkCount: 0,
    coverUrl: '', createDate: '', isOriginal: false, seriesId: 0, seriesTitle: '', seriesOrder: 0, content: '',
    characterCount: 0, readingTime: 0, viewCount: 0, charLabel: '', readMinutes: 0,
  };
  onTap: (novel: Novel) => void = () => {
  };
  @State cover: image.PixelMap | undefined = undefined;
  private pinnedUrl: string = '';
  private active: boolean = true;

  aboutToAppear(): void {
    this.active = true;
    const url = this.novel.coverUrl;
    if (url.length > 0) {
      const cached = ImageLoader.peek(url);
      if (cached !== undefined) {
        this.cover = cached;
        this.switchPin(url);
        return;
      }
      ImageLoader.load(url).then((pm: image.PixelMap | undefined) => {
        if (pm !== undefined && this.active) {
          this.cover = pm;
          this.switchPin(url);
        }
      });
    }
  }

  aboutToDisappear(): void {
    this.active = false;
    this.switchPin('');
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

  build() {
    Row({ space: 12 }) {
      if (this.cover !== undefined) {
        Image(this.cover).width(56).height(76).borderRadius(Radius.small).objectFit(ImageFit.Cover)
      } else {
        Column() { Text(I18n.t('search_category_novels', '小说')).fontSize(11).fontColor(Theme.textSecondary) }
          .width(56).height(76).borderRadius(Radius.small).backgroundColor(Theme.glassStrong).justifyContent(FlexAlign.Center)
      }
      Column({ space: 3 }) {
        Text(this.novel.title).fontSize(14).fontColor(Theme.textPrimary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.novel.userName + ' · ' + this.novel.charLabel).fontSize(11).fontColor(Theme.textSecondary)
        Text(this.novel.description).fontSize(11).fontColor(Theme.textMuted).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding(12)
    .borderRadius(Radius.medium)
    .backgroundColor(Theme.glass)
    .border({ width: 1, color: Theme.glassBorder })
    .onClick(() => {
      this.onTap(this.novel);
    })
  }
}

/** 热门标签墙卡片：紧凑型首图卡（高度 74vp）+ 标签名。 */
@Component
struct TagTile {
  item: RecommendedTagItem = { tag: '', coverUrl: '' };
  onTap: (tag: string) => void = () => {
  };
  @State cover: image.PixelMap | undefined = undefined;
  private pinnedUrl: string = '';
  private active: boolean = true;

  aboutToAppear(): void {
    this.active = true;
    const url = this.item.coverUrl;
    if (url.length > 0) {
      const cached = ImageLoader.peek(url);
      if (cached !== undefined) {
        this.cover = cached;
        this.switchPin(url);
        return;
      }
      ImageLoader.load(url).then((pm: image.PixelMap | undefined) => {
        if (pm !== undefined && this.active) {
          this.cover = pm;
          this.switchPin(url);
        }
      });
    }
  }

  aboutToDisappear(): void {
    this.active = false;
    this.switchPin('');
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

  build() {
    Stack({ alignContent: Alignment.BottomStart }) {
      if (this.cover !== undefined) {
        Image(this.cover)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
      } else {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(Theme.placeholder)
      }
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 180,
          colors: [['#00000000', 0.35], ['#99000000', 1.0]],
        })
      Text(this.item.tag)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .padding({ left: 9, right: 9, bottom: 7 })
    }
    .width('48.5%')
    .height(74)
    .borderRadius(Radius.medium)
    .clip(true)
    .backgroundColor(Theme.glass)
    .border({ width: 1, color: Theme.glassBorder })
    .margin({ bottom: 8 })
    .onClick(() => {
      this.onTap(this.item.tag);
    })
  }
}

/**
 * 搜索页（作品 / 画师 / 小说，`#标签` 精确标签搜索，排序与翻页跟随共享层规则）。
 *
 * 布局状态：
 * - 浏览态（!editing && !searched）：紧凑热门标签墙（4 张，可展开到 8 张）+ 搜索历史；
 * - 编辑态（editing）：隐藏大标题/排序/筛选，优先显示搜索历史（单条删除 + 清空）与搜索建议；
 *   搜索框聚焦时通过 onEditingChange 通知宿主隐藏底部 Dock；
 * - 结果态（searched）：结果网格（加载/空/错误）、分页、门槛筛选；提交时收起键盘。
 * 系统返回由 NavManager 的 "tab:search" 拦截器按「编辑中 -> 退出编辑」「结果 -> 搜索主页面」消费。
 */
@Component
export struct SearchPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('topInsetVp') topInset: number = TOP_INSET_FALLBACK_VP;
  @StorageProp('windowWidthVp') windowWidthVp: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  /** Notifies the host shell when the search box enters/leaves editing (dock hides while editing). */
  onEditingChange: (editing: boolean) => void = () => {
  };
  @State query: string = '';
  @State editing: boolean = false;
  @State cancelPressed: boolean = false;
  @State fieldFocus: boolean = false;
  @State mode: string = 'works';
  @State sort: number = 0;
  @State items: Illust[] = [];
  @State novels: Novel[] = [];
  @State users: PixivUser[] = [];
  @State nextUrl: string = '';
  @State page: number = 1;
  @State loading: boolean = false;
  @State loadingMore: boolean = false;
  @State error: string = '';
  @State feedStatus: FeedStatus = 'loading';
  @State searched: boolean = false;
  @State history: string[] = [];
  @State endReached: boolean = false;
  @State showFilter: boolean = false;
  @State minBookmarks: number = 0;
  @State minViews: number = 0;
  @State tags: RecommendedTagItem[] = [];
  @State tagsExpanded: boolean = false;
  @State tagsLoading: boolean = false;
  @State realSuggestions: string[] = [];
  // 官方 SegmentButton（@kit.ArkUI advanced）：搜索分类/排序胶囊组的系统级实现，
  // 选中默认色即 $r('sys.color.ohos_id_color_emphasize')，selectedIndexes 走 @Link 双向。
  @State categoryIndex: number[] = [0];
  @State sortIndex: number[] = [0];
  // 分段按钮文案走 I18n 词条（AppState.init 已先于页面构造完成语言解析）；
  // 英文长词由 SegmentButton 胶囊内部单行省略兜底。
  @State categoryOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: I18n.t('search_category_works', '作品') },
      { text: I18n.t('search_category_users', '画师') },
      { text: I18n.t('search_category_novels', '小说') },
    ] as ItemRestriction<SegmentButtonTextItem>,
    multiply: false,
  });
  @State sortOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: I18n.t('search_sort_popular', '热门') },
      { text: I18n.t('search_sort_newest', '最新') },
      { text: I18n.t('search_sort_oldest', '最早') },
    ] as ItemRestriction<SegmentButtonTextItem>,
    multiply: false,
  });
  @StorageProp('dockBlurMode') dockBlurMode: string = 'balanced';
  @StorageProp('ambientDock') ambientDock: number = 1;
  @StorageProp('ambientLevel') ambientLevel: number = 1;
  @StorageProp('ambientBlend') ambientBlend: number = 0.5;

  /** 搜索红圈区与 Dock 共用模糊档位 + 低频光感映射。 */
  private headerBlurStyle(): BlurStyle {
    return dockBlurStyle(normalizeDockBlurMode(this.dockBlurMode));
  }

  private headerBlurScale(): number {
    return dockBlurScale(normalizeDockBlurMode(this.dockBlurMode));
  }

  private headerScrim(): string {
    return dockScrimFor(normalizeDockBlurMode(this.dockBlurMode), Theme.isLight(), this.ambientDock !== 0, this.ambientLevel, this.ambientBlend);
  }

  private fieldScrim(): string {
    return dockSurfaceFor(normalizeDockBlurMode(this.dockBlurMode), Theme.isLight(), this.ambientDock !== 0, this.ambientLevel, this.ambientBlend);
  }
  private searchController: SearchController = new SearchController();
  private contentScroller: Scroller = new Scroller();
  private backHandler: () => boolean = () => this.handleBackKey();
  private suggestTimer: number = -1;
  private tagsGuardTimer: number = -1;
  private searchToken: number = 0;
  private queryRunner: FeedQueryRunner = new FeedQueryRunner();
  private suggestCache: Map<string, string[]> = new Map<string, string[]>();
  /** 预填候选（仅填补缺失词条，不覆盖用户输入；校验失败回退既有 I18n 文案）。 */
  @State prefillPlaceholder: string = '';

  aboutToAppear(): void {
    this.applyPrefill();
    this.history = AppState.get().searchHistory.slice();
    this.minBookmarks = AppState.get().minBookmarks;
    this.minViews = AppState.get().minViews;
    this.loadTags();
    NavManager.setInterceptor('tab:search', this.backHandler);
  }

  aboutToDisappear(): void {
    NavManager.removeInterceptorIf('tab:search', this.backHandler);
    this.cancelSuggestionTimer();
    if (this.tagsGuardTimer >= 0) {
      clearTimeout(this.tagsGuardTimer);
      this.tagsGuardTimer = -1;
    }
    this.tagsLoading = false;
    this.onEditingChange(false);
  }

  /** 二级状态切换时把滚动位置复位到顶部：返回上级界面不再停在半截内容上做二次重排。 */
  private resetContentScroll(): void {
    try {
      this.contentScroller.scrollTo({ xOffset: 0, yOffset: 0, animation: false });
    } catch (e) {
    }
  }

  // ---------- editing state ----------

  private setEditing(value: boolean): void {
    if (this.editing === value) {
      return;
    }
    this.editing = value;
    this.resetContentScroll();
    if (value) {
      this.scheduleRealSuggestions();
    } else {
      this.cancelSuggestionTimer();
      this.cancelPressed = false;
      // 焦点可能移到非可聚焦控件而不触发 onBlur，退出编辑态时兜底回收光圈。
      this.fieldFocus = false;
    }
    this.onEditingChange(value);
  }

  /** Back priority inside search: exit editing -> leave results subpage -> not handled. */
  private handleBackKey(): boolean {
    if (this.editing) {
      this.setEditing(false);
      try {
        this.searchController.stopEditing();
      } catch (e) {
      }
      return true;
    }
    if (this.searched) {
      this.searched = false;
      this.resetContentScroll();
      return true;
    }
    return false;
  }

  private onEditChange(isEditing: boolean): void {
    this.setEditing(isEditing);
  }

  private submitSearch(value?: string): void {
    if (value !== undefined) {
      this.query = value;
    }
    if (this.query.trim().length === 0) {
      safeToast(this.getUIContext(), I18n.t('search_input_required', '请输入关键词，或用 #标签 搜索'));
      return;
    }
    this.setEditing(false);
    try {
      this.searchController.stopEditing();
    } catch (e) {
    }
    this.doSearch(true);
  }

  private cancelEditing(): void {
    this.cancelPressed = false;
    this.setEditing(false);
    try {
      this.searchController.stopEditing();
    } catch (e) {
    }
    NavManager.hideKeyboard();
  }

  // ---------- real search suggestions (pixiv tag info) ----------

  private cancelSuggestionTimer(): void {
    if (this.suggestTimer >= 0) {
      clearTimeout(this.suggestTimer);
      this.suggestTimer = -1;
    }
  }

  private scheduleRealSuggestions(): void {
    this.cancelSuggestionTimer();
    const kw = this.query.trim();
    if (kw.length === 0 || this.mode === 'users') {
      this.realSuggestions = [];
      return;
    }
    const key = this.mode + ':' + kw.toLowerCase();
    const cached = this.suggestCache.get(key);
    if (cached !== undefined) {
      this.realSuggestions = cached;
      return;
    }
    this.suggestTimer = setTimeout(() => {
      this.suggestTimer = -1;
      this.fetchRealSuggestions(kw, key);
    }, 400);
  }

  /** Related tags from pixiv `ajax/search/tags/{tag}` (real data; failures are silently ignored). */
  private async fetchRealSuggestions(kw: string, key: string): Promise<void> {
    const info = await PixivService.tagInfo(kw);
    if (info === undefined) {
      return;
    }
    const out: string[] = [];
    const pushTag = (value: string): void => {
      const t = value.trim();
      if (t.length > 0 && t.toLowerCase() !== kw.toLowerCase() && out.indexOf(t) < 0 && out.length < 6) {
        out.push(t);
      }
    };
    info.siblings.forEach((t: string) => {
      pushTag(t);
    });
    info.children.forEach((t: string) => {
      pushTag(t);
    });
    this.suggestCache.set(key, out);
    if (this.editing && this.query.trim().toLowerCase() === kw.toLowerCase() &&
      (this.mode + ':' + this.query.trim().toLowerCase()) === key) {
      this.realSuggestions = out;
    }
  }

  /** Suggestions matching the current category (works/novels: real tag info; users: search action). */
  private currentSuggestions(): SuggestionItem[] {
    const kw = this.query.trim();
    if (kw.length === 0) {
      return [];
    }
    const out: SuggestionItem[] = [];
    if (this.mode === 'users') {
      const only: SuggestionItem = { label: I18n.tf('search_suggestion_artist', '搜索画师「%s」', kw), query: kw, hint: I18n.t('search_category_users', '画师') };
      out.push(only);
      return out;
    }
    const low = kw.toLowerCase();
    this.realSuggestions.forEach((tag: string) => {
      const item: SuggestionItem = { label: '#' + tag, query: '#' + tag, hint: I18n.t('search_related_tags', '相关标签') };
      out.push(item);
    });
    this.tags.forEach((t: RecommendedTagItem) => {
      const tl = t.tag.toLowerCase();
      if (tl.includes(low) || low.includes(tl)) {
        const q = '#' + t.tag;
        let exists = false;
        out.forEach((o: SuggestionItem) => {
          if (o.query === q) {
            exists = true;
          }
        });
        if (!exists) {
          const item: SuggestionItem = { label: q, query: q, hint: I18n.t('search_tag_token', '标签') };
          out.push(item);
        }
      }
    });
    const direct: SuggestionItem = { label: I18n.tf('search_suggestion_direct', '搜索「%s」', kw), query: kw, hint: I18n.t('search_action', '搜索') };
    out.push(direct);
    return out.slice(0, 9);
  }

  // ---------- history ----------

  private async removeHistory(kw: string): Promise<void> {
    await AppState.get().removeSearchHistory(kw);
    this.history = AppState.get().searchHistory.slice();
  }

  private async clearHistory(): Promise<void> {
    await AppState.get().clearSearchHistory();
    this.history = [];
    safeToast(this.getUIContext(), I18n.t('search_clear_history_done', '已清空搜索历史'));
  }

  // ---------- tag wall ----------

  /**
   * 预填接入（Search 场景）：候选词条来自本地候选表（按语种），经 Prefill 本地约束校验/合并/降级。
   * 只填补「没有值」的词条；已被用户编辑/锁定（lockedKeys）或校验失败 → 保持既有 I18n 文案。
   */
  private applyPrefill(): void {
    const lang = I18n.language();
    const allowed: Array<string> = ['search_placeholder', 'search_hint'];
    const base: Record<string, string> = {
      'search_placeholder': '搜索作品、画师或小说',
      'search_hint': '输入关键词，或用 #标签 精确搜索，例如：#猫 #女の子',
    };
    const existing: Record<string, string> = {
      'search_placeholder': I18n.t('search_placeholder', '搜索作品、画师或小说'),
      'search_hint': I18n.t('search_hint', '输入关键词，或用 #标签 精确搜索，例如：#猫 #女の子'),
    };
    const locked: Array<string> = ['search_hint'];
    const candidates: Array<PrefillItem> = [];
    const c1: PrefillItem = { key: 'search_placeholder', lang: lang, value: I18n.t('search_placeholder', '搜索作品、画师或小说'), priority: 1 };
    candidates.push(c1);
    const result = Prefill.apply('search', candidates, existing, locked, allowed, base);
    const v = result.values['search_placeholder'];
    this.prefillPlaceholder = v !== undefined && v.length > 0 ? v : existing['search_placeholder'];
  }

  private visibleTags(): RecommendedTagItem[] {
    return this.tags.slice(0, this.tagsExpanded ? TAGS_EXPANDED : TAGS_COLLAPSED);
  }

  private async loadTags(): Promise<void> {
    if (this.tagsLoading) {
      return;
    }
    this.tagsLoading = true;
    // 超时兜底解锁：网络挂起/异常不会让「热门标签」永久停在加载态。
    if (this.tagsGuardTimer >= 0) {
      clearTimeout(this.tagsGuardTimer);
    }
    this.tagsGuardTimer = setTimeout(() => {
      this.tagsGuardTimer = -1;
      this.tagsLoading = false;
    }, 8000);
    let items: RecommendedTagItem[] = [];
    try {
      items = await TagWallService.load(TAGS_EXPANDED);
    } catch (e) {
      items = [];
    } finally {
      if (this.tagsGuardTimer >= 0) {
        clearTimeout(this.tagsGuardTimer);
        this.tagsGuardTimer = -1;
      }
      this.tagsLoading = false;
    }
    this.tags = items;
    let missing = 0;
    items.forEach((item: RecommendedTagItem) => {
      if (item.coverUrl.length === 0) {
        missing++;
      }
    });
    if (missing > 0) {
      setTimeout(() => {
        TagWallService.fillMissing(items).then((filled: RecommendedTagItem[]) => {
          this.tags = filled;
        }).catch((err: Error) => {
        });
      }, 3500);
    }
  }

  private searchWithTag(tag: string): void {
    const token = core().searchQueryTagToken(tag);
    if (token.length === 0) {
      return;
    }
    const parts = this.query.trim().split(new RegExp('\\s+')).filter((part: string) => part.length > 0);
    let exists = false;
    parts.forEach((part: string) => {
      if (part.toLowerCase() === token.toLowerCase()) {
        exists = true;
      }
    });
    if (!exists) {
      parts.push(token);
    }
    this.query = parts.join(' ');
    this.submitSearch();
  }

  // ---------- filters / search ----------

  private bookmarkLabel(level: number): string {
    if (level <= 0) {
      return I18n.t('search_filter_any', '不限');
    }
    if (level % 10000 === 0) {
      // 英文没有「万」：整万用 k 表示（10000 → 10k+），中文保持原格式。
      return I18n.isEnglish() ? (level / 1000) + 'k+' : Math.floor(level / 10000) + '万+';
    }
    if (level >= 10000) {
      return I18n.isEnglish() ? Math.floor(level / 1000) + 'k+' : Math.floor(level / 1000) + '千+';
    }
    return level + '+';
  }

  private viewLabel(level: number): string {
    return level <= 0 ? I18n.t('search_filter_any', '不限') : level + '+';
  }

  private async applyFilters(): Promise<void> {
    await AppState.get().updateSearchFilters(this.minBookmarks, this.minViews);
    if (this.searched && this.mode === 'works') {
      this.doSearch(true);
    }
  }

  private selectMode(m: string): void {
    if (this.mode === m) {
      return;
    }
    this.mode = m;
    this.categoryIndex = [CATEGORIES.indexOf(m)];
    this.page = 1;
    this.scheduleRealSuggestions();
    if (this.searched && !this.editing) {
      this.doSearch(true);
    }
  }

  private async doSearch(reset: boolean): Promise<void> {
    if (this.query.trim().length === 0) {
      return;
    }
    if (reset) {
      this.page = 1;
      this.nextUrl = '';
      this.endReached = false;
      this.error = '';
      this.searched = true;
      this.resetContentScroll();
      await AppState.get().addSearchHistory(this.query.trim());
      this.history = AppState.get().searchHistory.slice();
    }
    if (this.mode === 'works' && !reset && this.endReached) {
      return;
    }
    const token = ++this.searchToken;
    const modeAt = this.mode;
    const sortAt = this.sort;
    const queryAt = this.query.trim();
    let seqAt: number = 0;
    if (modeAt !== 'works') {
      this.queryRunner.invalidate();
    } else {
      this.feedStatus = 'loading';
    }
    this.loading = true;
    try {
      if (modeAt === 'works') {
        const spec: QuerySpec = {
          scope: 'search',
          query: queryAt,
          rankingMode: '',
          date: '',
          sort: sortAt,
          filters: 'minBookmarks=' + this.minBookmarks + '&minViews=' + this.minViews,
          page: reset ? 1 : this.page,
          cursor: reset ? '' : this.nextUrl,
          forceRefresh: reset,
          refreshNonce: nextFeedNonce(),
        };
        seqAt = this.queryRunner.latestSeq + 1;
        const out: FeedRunOutcome = await this.queryRunner.run(spec, async (): Promise<FeedFetchResult> => {
          const result = await PixivService.searchFiltered(spec.query, spec.page, spec.sort, spec.date, '', spec.cursor, 20, 6, spec.forceRefresh, spec.refreshNonce);
          return {
            items: result.items,
            nextUrl: result.nextUrl,
            nextPage: result.nextPage,
            endReached: result.endReached,
            error: result.error.length > 0 && result.items.length === 0 ? result.error : '',
          };
        });
        if (token !== this.searchToken || out.seq !== this.queryRunner.latestSeq || out.stale) {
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
          this.nextUrl = out.nextUrl;
          this.endReached = out.endReached;
          this.feedStatus = this.items.length === 0 ? 'empty' : 'success';
        }
      } else if (modeAt === 'users') {
        const users = await PixivService.searchUsers(queryAt);
        if (token !== this.searchToken) {
          return;
        }
        this.users = users;
        if (PixivService.lastError.length > 0 && this.users.length === 0) {
          this.error = PixivService.lastError;
        }
      } else {
        const novels = await PixivService.novelSearch(queryAt, this.page);
        if (token !== this.searchToken) {
          return;
        }
        this.novels = novels;
        if (PixivService.lastError.length > 0 && this.novels.length === 0) {
          this.error = PixivService.lastError;
        }
      }
    } catch (e) {
      if (token === this.searchToken && (modeAt !== 'works' || seqAt === 0 || seqAt === this.queryRunner.latestSeq)) {
        this.error = I18n.t('search_failed', '搜索失败，请检查网络后重试');
        if (modeAt === 'works') {
          this.items = [];
          this.feedStatus = 'error';
        } else if (modeAt === 'users') {
          this.users = [];
        } else {
          this.novels = [];
        }
      }
    } finally {
      if (token === this.searchToken && (modeAt !== 'works' || seqAt === 0 || seqAt === this.queryRunner.latestSeq)) {
        this.loading = false;
      }
    }
  }

  // ---------- builders ----------

  /** 搜索框官方焦点环：仅 Theme.accent 语义资源 + 层透明度收放，无常量色值/手绘贴图。 */
  @Builder
  fieldHalo() {
    Column()
      .width('100%')
      .height('100%')
      .borderRadius(Radius.capsule)
      .border({ width: 1.5, color: Theme.accent })
      .shadow({ radius: 12, color: Theme.accent, offsetX: 0, offsetY: 0 })
      .opacity(this.fieldFocus ? 0.3 : 0)
      .animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut })
      .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  idleArea() {
    Column({ space: 10 }) {
      if (this.tags.length > 0) {
        Row() {
          Text(I18n.t('search_hot_tags', '热门标签'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(Theme.textPrimary)
          Blank()
          if (this.tags.length > TAGS_COLLAPSED) {
            Row({ space: 2 }) {
              Text(this.tagsExpanded ? I18n.t('common_collapse', '收起') : I18n.t('common_expand', '展开'))
                .fontSize(12)
                .fontColor(Theme.accent)
              Icon({ name: this.tagsExpanded ? ICON_EXPAND_LESS : ICON_EXPAND_MORE, iconSize: 14, color: Theme.accent })
            }
            .padding({ left: 10, right: 4, top: 4, bottom: 4 })
            .onClick(() => {
              this.tagsExpanded = !this.tagsExpanded;
            })
          }
        }
        .width('100%')

        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
          ForEach(this.visibleTags(), (item: RecommendedTagItem) => {
            TagTile({
              item: item,
              onTap: (tag: string) => {
                this.searchWithTag(tag);
              },
            })
          }, (item: RecommendedTagItem) => item.tag + '_' + item.coverUrl)
        }
        .width('100%')
      } else if (this.tagsLoading) {
        Row({ space: 8 }) {
          LoadingProgress().width(18).height(18).color(Theme.accent)
          Text(I18n.t('search_tags_preparing', '正在准备热门标签…')).fontSize(12).fontColor(Theme.textMuted)
        }
        .width('100%')
      }
      Text(I18n.t('search_hint', '输入关键词，或用 #标签 精确搜索，例如：#猫 #女の子'))
        .fontSize(12)
        .fontColor(Theme.textMuted)
        .width('100%')
        .margin({ top: 2 })
      if (this.history.length > 0) {
        Text(I18n.t('search_history_hint', '搜索历史（长按可删除）'))
          .fontSize(12)
          .fontColor(Theme.textSecondary)
          .width('100%')
          .margin({ top: 4 })
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.history, (kw: string) => {
            Text(kw)
              .fontSize(12)
              .fontColor(Theme.textPrimary)
              .backgroundColor(Theme.glass)
              .border({ width: 1, color: Theme.glassBorder })
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(Radius.capsule)
              .margin({ right: 8, bottom: 8 })
              .onClick(() => {
                this.query = kw;
                this.submitSearch();
              })
              .gesture(LongPressGesture().onAction(async () => {
                await this.removeHistory(kw);
              }))
          }, (kw: string, idx: number) => kw + '_' + idx)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding({ top: 6 })
    .transition(TransitionEffect.asymmetric(
      TransitionEffect.translate({ y: 8 }).animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut }),
      TransitionEffect.IDENTITY,
    ))
  }

  /** Dedicated editing state: search history first (single delete + clear), then real suggestions. */
  @Builder
  editingArea() {
    Column({ space: 10 }) {
      Row() {
        Text(I18n.t('search_history_title', '搜索历史'))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.textPrimary)
        Blank()
        if (this.history.length > 0) {
          Text(I18n.t('common_clear', '清空'))
            .fontSize(12)
            .fontColor(Theme.danger)
            .padding({ left: 10, right: 4, top: 4, bottom: 4 })
            .onClick(() => {
              this.clearHistory();
            })
        }
      }
      .width('100%')

      if (this.history.length === 0) {
        Text(I18n.t('search_history_empty', '暂无搜索历史'))
          .fontSize(12)
          .fontColor(Theme.textMuted)
          .width('100%')
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.history, (kw: string) => {
            Row({ space: 2 }) {
              Text(kw)
                .fontSize(12)
                .fontColor(Theme.textPrimary)
                // 长词（如 #PUKEY_GODDESS_SHOT_TRICK）单行省略，不把胶囊撑到换行。
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .constraintSize({ maxWidth: 220 })
                .padding({ top: 6, bottom: 6 })
                .onClick(() => {
                  this.query = kw;
                  this.submitSearch();
                })
              Row() {
                Icon({ name: ICON_CLOSE, iconSize: 12, color: Theme.textMuted })
              }
              .padding({ left: 6, right: 2, top: 4, bottom: 4 })
              // 删除键热区 ≥ 24vp，无障碍标签走 i18n（× 与 Clear 状态同步）。
              .constraintSize({ minWidth: 24, minHeight: 24 })
              .accessibilityText(I18n.tf('search_history_delete_a11y', '删除 %s', kw))
              .onClick(() => {
                this.removeHistory(kw);
              })
            }
            .padding({ left: 10, right: 6 })
            .borderRadius(Radius.capsule)
            .backgroundColor(Theme.glass)
            .border({ width: 1, color: Theme.glassBorder })
            .margin({ right: 8, bottom: 8 })
          }, (kw: string) => 'hist_' + kw)
        }
        .width('100%')
      }

      if (this.query.trim().length > 0) {
        Row() {
          Text(I18n.t('search_suggestions', '搜索建议'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(Theme.textPrimary)
          Blank()
          Text(this.mode === 'users' ? I18n.t('search_users_no_suggest', '画师暂无在线联想') : (this.realSuggestions.length > 0 ? I18n.t('search_suggestion_from_pixiv', '含 pixiv 相关标签') : I18n.t('search_suggestion_enter', '按回车直接搜索')))
            .fontSize(11)
            .fontColor(Theme.textMuted)
        }
        .width('100%')
        .margin({ top: 4 })

        Column() {
          ForEach(this.currentSuggestions(), (s: SuggestionItem, idx: number) => {
            if (idx > 0) {
              Divider()
                .color(Theme.cardBorder)
                .strokeWidth(0.5)
                .margin({ left: 12, right: 12 })
            }
            Row({ space: 10 }) {
              Text(s.hint)
                .fontSize(11)
                .fontColor(Theme.accent)
                .width(s.hint.length > 2 ? 52 : 34)
              Text(s.label)
                .fontSize(14)
                .fontColor(Theme.textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Icon({ name: ICON_FORWARD, iconSize: 16, color: Theme.textMuted })
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 11, bottom: 11 })
            .onClick(() => {
              this.query = s.query;
              this.submitSearch();
            })
          }, (s: SuggestionItem, idx: number) => s.hint + '_' + s.label + '_' + idx)
        }
        .width('100%')
        .borderRadius(Radius.medium)
        .backgroundColor(Theme.glass)
        .border({ width: 1, color: Theme.glassBorder })
        .clip(true)
      }
    }
    .width('100%')
    .padding({ top: 6 })
    .transition(TransitionEffect.asymmetric(
      TransitionEffect.translate({ y: 8 }).animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut }),
      TransitionEffect.IDENTITY,
    ))
  }

  private hasVisibleResults(): boolean {
    if (this.mode === 'works') {
      return this.items.length > 0;
    }
    if (this.mode === 'users') {
      return this.users.length > 0;
    }
    return this.novels.length > 0;
  }

  @Builder
  resultsArea() {
    if (this.loading && !this.hasVisibleResults()) {
      StatusHint({ text: I18n.t('search_loading', '正在搜索…'), loading: true })
    } else if (this.error.length > 0 && !this.hasVisibleResults()) {
      StatusHint({
        text: this.error,
        loading: false,
        onRetry: () => {
          this.doSearch(true);
        },
      })
    } else if (this.mode === 'works') {
      if (this.feedStatus === 'error') {
        StatusHint({
          text: this.error.length > 0 ? this.error : I18n.t('search_failed', '搜索失败，请检查网络后重试'),
          loading: false,
          onRetry: () => {
            this.doSearch(true);
          },
        })
      } else if (this.feedStatus === 'empty' || this.items.length === 0) {
        StatusHint({
          text: I18n.t('search_empty_works', '没有找到相关作品，换个关键词试试'),
          loading: false,
          onRetry: () => {
            this.doSearch(true);
          },
        })
      } else {
        Column({ space: 10 }) {
          IllustGrid({
            items: this.items,
            columns: AppState.get().columns,
            heroTab: 'search',
            onTap: (illust: Illust) => {
              this.onOpen(new Route('detail', illust, undefined, undefined, undefined, heroIdFor('search', illust.id)));
            },
          })
          if (!this.endReached) {
            Button(this.loadingMore ? I18n.t('common_loading_more', '加载中…') : I18n.t('common_load_more', '加载更多'))
              .fontSize(13)
              .backgroundColor(Theme.glassStrong)
              .fontColor(Theme.textPrimary)
              .enabled(!this.loadingMore)
              .onClick(() => {
                this.loadingMore = true;
                this.doSearch(false).finally(() => {
                  this.loadingMore = false;
                });
              })
          } else {
            Text(I18n.t('common_end_reached', '已经到底了')).fontSize(12).fontColor(Theme.textMuted)
          }
        }
      }
    } else if (this.mode === 'users') {
      if (this.users.length === 0) {
        StatusHint({ text: I18n.t('search_empty_users', '没有找到相关画师'), loading: false })
      } else {
        Column({ space: 8 }) {
          ForEach(this.users, (user: PixivUser) => {
            UserRow({
              user: user,
              onTap: (u: PixivUser) => {
                this.onOpen(new Route('actor', undefined, undefined, u.userId));
              },
            })
          }, (user: PixivUser) => '' + user.userId)
        }
      }
    } else {
      if (this.novels.length === 0) {
        StatusHint({ text: I18n.t('search_empty_novels', '没有找到相关小说'), loading: false })
      } else {
        Column({ space: 8 }) {
          ForEach(this.novels, (novel: Novel) => {
            NovelRow({
              novel: novel,
              onTap: (n: Novel) => {
                this.onOpen(new Route('novel_reader', undefined, n));
              },
            })
          }, (novel: Novel) => '' + novel.id)
          Button(I18n.t('common_load_more', '加载更多'))
            .fontSize(13)
            .backgroundColor(Theme.glassStrong)
            .fontColor(Theme.textPrimary)
            .onClick(() => {
              this.page++;
              this.doSearch(false);
            })
        }
      }
    }
  }

  @Builder
  resultArea() {
    if (this.editing) {
      this.editingArea()
    } else if (!this.searched) {
      this.idleArea()
    } else {
      Column() {
        this.resultsArea()
      }
      .width('100%')
      .transition(TransitionEffect.asymmetric(
        TransitionEffect.translate({ y: 8 }).animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut }),
        TransitionEffect.IDENTITY,
      ))
    }
  }

  build() {
    // Stack 子项默认居中：加深色背景铺满后，内容列按 maxWidth 居中。
    Stack({ alignContent: Alignment.Top }) {
      GlassBackground()
      Column() {
        // 顶栏容器仅承载布局；材质拆分到搜索框/分类组/排序组独立板块。
        Column() {
        if (!this.editing) {
          Row() {
            Text(I18n.t('search_title', '搜索'))
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.textPrimary)
          }
          .width('100%')
          .padding({ left: gridMargin(), right: gridMargin(), top: 14 + this.topInset, bottom: 8 })
          // 出场一律 IDENTITY 瞬时移除：防止退出编辑态时标题/历史/取消残留半透叠影；
          // 进场仅位移不叠透明度，避免恢复浏览态时整页被淡入「洗白」。
          .transition(TransitionEffect.asymmetric(
            TransitionEffect.translate({ y: -8 }).animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut }),
            TransitionEffect.IDENTITY,
          ))
        }

        // HarmonyOS native Search bar
        Row({ space: 6 }) {
          Search({ value: $$this.query, placeholder: this.prefillPlaceholder.length > 0 ? this.prefillPlaceholder : I18n.t('search_placeholder', '搜索作品、画师或小说'), controller: this.searchController })
            .layoutWeight(1)
            .height(44)
            .backgroundColor(this.fieldScrim())
            .borderRadius(Radius.capsule)
            .border({ width: 1, color: Theme.cardBorder })
            .backgroundBlurStyle(this.headerBlurStyle(), { adaptiveColor: AdaptiveColor.DEFAULT, scale: this.headerBlurScale() })
            .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })
            .placeholderColor(Theme.textMuted)
            .placeholderFont({ size: 15 })
            .textFont({ size: 15, weight: FontWeight.Regular })
            .fontColor(Theme.textPrimary)
            .caretStyle({ color: Theme.accent, width: 2 })
            .searchIcon({ size: 18, color: this.editing ? Theme.accent : Theme.textSecondary })
            .cancelButton({ style: CancelButtonStyle.INPUT, icon: { size: 16, color: Theme.textSecondary } })
            // 编辑态：搜索框内不再保留文字搜索按钮（避免与框外「取消」双重挤压输入框），
            // 只保留系统清除 X；提交仍可走键盘「搜索」键（enterKeyType=Search）与 onSubmit。
            .searchButton(this.editing ? '' : (this.loading ? I18n.t('search_action_busy', '搜索中') : I18n.t('search_action', '搜索')), { fontSize: 14, fontColor: this.loading ? Theme.textMuted : Theme.accent })
            .enterKeyType(EnterKeyType.Search)
            .enableKeyboardOnFocus(true)
            .overlay(this.fieldHalo(), { align: Alignment.Center })
            .onFocus(() => {
              this.fieldFocus = true;
            })
            .onBlur(() => {
              this.fieldFocus = false;
            })
            .onChange((value: string) => {
              this.query = value;
              if (this.editing) {
                this.scheduleRealSuggestions();
              }
            })
            .onEditChange((isEditing: boolean) => {
              this.onEditChange(isEditing);
            })
            .onSubmit((value: string) => {
              this.submitSearch(value);
            })
          if (this.editing) {
            Text(I18n.t('common_cancel', '取消'))
              .fontSize(14)
              .fontColor(Theme.accent)
              // 编辑态：框外「取消」单行省略，避免长词（Cancel）被挤压换行撑爆 44vp 行高。
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .padding({ left: 12, right: 12, top: 9, bottom: 9 })
              .borderRadius(Radius.capsule)
              .backgroundColor(Theme.bgElevated)
              .flexShrink(0)
              .opacity(this.cancelPressed ? 0.55 : 1)
              .onTouch((event: TouchEvent) => {
                if (event.type === TouchType.Down) {
                  this.cancelPressed = true;
                } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                  this.cancelPressed = false;
                }
              })
              .transition(TransitionEffect.asymmetric(
                TransitionEffect.translate({ x: 12 }).animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut }),
                TransitionEffect.IDENTITY,
              ))
              .onClick(() => {
                this.cancelEditing();
              })
          }
        }
        .padding({ left: gridMargin(), right: gridMargin(), top: this.editing ? 14 + this.topInset : 0, bottom: 8 })
        .width('100%')
        .animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut })

        // Category switch (works / users / novels), sort only in browse/results mode.
        // 分类组与排序组为独立玻璃板块，内部使用官方 SegmentButton（系统胶囊分段控件，语义默认色）。
        // 双分段行：防超屏（窄屏 426vp 下 200+216+8+padding 会溢出右缘）——
        // 外层 clip(true) 裁掉溢出，两栏 flexShrink(1) 允许等比压缩，最大宽度受父宽约束；
        // 排序栏改用 visibility/opacity + 过渡平滑显隐，不再用 if 直接卸载（避免收起瞬间跳变）。
        Row({ space: 8 }) {
          Row({ space: 4 }) {
            SegmentButton({
              options: this.categoryOptions,
              selectedIndexes: $categoryIndex,
              onItemClicked: (index: number) => {
                this.selectMode(CATEGORIES[index]);
              },
            })
              .width('100%')
          }
          // 分类分段栏：横屏下封顶 280vp（3 枚等分），竖屏与排序并排时按比例收缩，不再推出右缘。
          .width(this.mode === 'works' && !this.editing ? '48%' : '100%')
          .constraintSize({ maxWidth: 280 })
          .flexShrink(1)
          .padding({ left: 4, right: 4, top: 3, bottom: 3 })
          .borderRadius(Radius.capsule)
          .border({ width: 1, color: Theme.cardBorder })
          .backgroundBlurStyle(this.headerBlurStyle(), { adaptiveColor: AdaptiveColor.DEFAULT, scale: this.headerBlurScale() })
          .backgroundColor(this.headerScrim())
          .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })

          // 排序分段栏常驻节点，仅显隐（透明度/平移过渡），避免收起/展开时布局跳变。
          Row({ space: 4 }) {
            SegmentButton({
              options: this.sortOptions,
              selectedIndexes: $sortIndex,
              onItemClicked: (index: number) => {
                if (this.sort === index) {
                  return;
                }
                this.sort = index;
                if (this.searched) {
                  this.doSearch(true);
                }
              },
            })
              .width('100%')
          }
          // 仅 works 浏览态占宽（48% 封顶 216vp）；其余形态宽 0 + Hidden，分类栏可用满整行。
          .width(this.mode === 'works' && !this.editing ? '48%' : 0)
          .constraintSize({ maxWidth: 216 })
          .flexShrink(1)
          .padding({ left: 4, right: 4, top: 3, bottom: 3 })
          .borderRadius(Radius.capsule)
          .border({ width: 1, color: Theme.cardBorder })
          .backgroundBlurStyle(this.headerBlurStyle(), { adaptiveColor: AdaptiveColor.DEFAULT, scale: this.headerBlurScale() })
          .backgroundColor(this.headerScrim())
          .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })
          .opacity(this.mode === 'works' && !this.editing ? 1 : 0)
          .translate({ x: this.mode === 'works' && !this.editing ? 0 : 12 })
          .visibility(this.mode === 'works' && !this.editing ? Visibility.Visible : Visibility.Hidden)
          .hitTestBehavior(this.mode === 'works' && !this.editing ? HitTestMode.Default : HitTestMode.None)
        }
        .padding({ left: gridMargin(), right: gridMargin(), bottom: 10 })
        .width('100%')
        .clip(true)
        // 分段栏整体左对齐，右侧余量留空：横屏下两组不铺满、间距不被拉散。
        .justifyContent(FlexAlign.Start)
        }
        .width('100%')

        if (this.mode === 'works' && this.searched && !this.editing) {
          Column() {
            Column({ space: 6 }) {
              Row({ space: 8 }) {
                Row({ space: 4 }) {
                  Icon({ name: ICON_FILTER, iconSize: 14, color: Theme.textPrimary })
                  Text(I18n.t('search_filter', '筛选')).fontSize(12).fontColor(Theme.textPrimary)
                }
                Text(I18n.t('search_filter_bookmarks_label', '收藏 ') + this.bookmarkLabel(this.minBookmarks) + I18n.t('search_filter_views_label', ' · 浏览 ') + this.viewLabel(this.minViews))
                  .fontSize(12)
                  .fontColor(this.minBookmarks > 0 || this.minViews > 0 ? Theme.accent : Theme.textMuted)
                  .layoutWeight(1)
                Text(this.showFilter ? I18n.t('common_collapse', '收起') : I18n.t('search_filter_adjust', '调整'))
                  .fontSize(12)
                  .fontColor(Theme.accent)
                  .onClick(() => {
                    this.showFilter = !this.showFilter;
                  })
              }
              .width('100%')

              if (this.showFilter) {
                Text(I18n.t('search_filter_bookmarks_threshold', '收藏门槛（登录后生效）')).fontSize(11).fontColor(Theme.textMuted).width('100%')
                Flex({ wrap: FlexWrap.Wrap }) {
                  ForEach(BOOKMARK_LEVELS, (lv: number) => {
                    Text(this.bookmarkLabel(lv))
                      .fontSize(12)
                      .fontColor(this.minBookmarks === lv ? Color.White : Theme.textSecondary)
                      .backgroundColor(this.minBookmarks === lv ? Theme.accentStrong : Theme.glass)
                      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                      .borderRadius(Radius.capsule)
                      .margin({ right: 6, bottom: 6 })
                      .onClick(() => {
                        this.minBookmarks = lv;
                        this.applyFilters();
                      })
                  }, (lv: number) => 'bm_' + lv)
                }
                .width('100%')

                Text(I18n.t('search_filter_views_threshold', '浏览量门槛（登录后生效）')).fontSize(11).fontColor(Theme.textMuted).width('100%')
                Flex({ wrap: FlexWrap.Wrap }) {
                  ForEach(VIEW_LEVELS, (lv: number) => {
                    Text(this.viewLabel(lv))
                      .fontSize(12)
                      .fontColor(this.minViews === lv ? Color.White : Theme.textSecondary)
                      .backgroundColor(this.minViews === lv ? Theme.accentStrong : Theme.glass)
                      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                      .borderRadius(Radius.capsule)
                      .margin({ right: 6, bottom: 6 })
                      .onClick(() => {
                        this.minViews = lv;
                        this.applyFilters();
                      })
                  }, (lv: number) => 'mv_' + lv)
                }
                .width('100%')

                Text(I18n.t('search_filter_note', '筛选结果不足时会自动往后翻页（最多 10 页）；混合关键词 + #标签时标签会逐条过滤。'))
                  .fontSize(10)
                  .fontColor(Theme.textMuted)
                  .width('100%')
              }
            }
            .padding(10)
            .width('100%')
            .borderRadius(Radius.medium)
            .backgroundColor(Theme.glass)
            .border({ width: 1, color: Theme.glassBorder })
          }
          .width('100%')
          .padding({ left: gridMargin(), right: gridMargin(), bottom: 8 })
        }

        Scroll(this.contentScroller) {
          Column() {
            this.resultArea()
          }
          .padding({ left: gridMargin(), right: gridMargin(), bottom: dockContentInset(this.bottomIndicatorHeight) })
          .width('100%')
          .constraintSize({ maxWidth: GRID_MAX_WIDTH })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .width('100%')
        .edgeEffect(EdgeEffect.Spring)
        .align(Alignment.Top)
        .onDidScroll((xOffset: number, yOffset: number, state: ScrollState) => {
          DockMotion.scroll(yOffset, state);
        })
        .onReachStart(() => {
          DockMotion.revealDock();
        })
      }
      // 横屏/超宽屏：整页内容（标题 / 搜索框 / 分段栏 / 筛选 / 结果）同一最大宽度并居中，左缘不对齐只出现在竖屏。
      .constraintSize({ maxWidth: GRID_MAX_WIDTH })
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
