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

  aboutToAppear(): void {
    if (this.user.avatarUrl.length > 0) {
      ImageLoader.load(this.user.avatarUrl).then((pm: image.PixelMap | undefined) => {
        if (pm !== undefined) {
          this.avatar = pm;
        }
      });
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

  aboutToAppear(): void {
    if (this.novel.coverUrl.length > 0) {
      ImageLoader.load(this.novel.coverUrl).then((pm: image.PixelMap | undefined) => {
        if (pm !== undefined) {
          this.cover = pm;
        }
      });
    }
  }

  build() {
    Row({ space: 12 }) {
      if (this.cover !== undefined) {
        Image(this.cover).width(56).height(76).borderRadius(Radius.small).objectFit(ImageFit.Cover)
      } else {
        Column() { Text('小说').fontSize(11).fontColor(Theme.textSecondary) }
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

  aboutToAppear(): void {
    if (this.item.coverUrl.length > 0) {
      ImageLoader.load(this.item.coverUrl).then((pm: image.PixelMap | undefined) => {
        if (pm !== undefined) {
          this.cover = pm;
        }
      });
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
  @State categoryOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '作品' },
      { text: '画师' },
      { text: '小说' },
    ] as ItemRestriction<SegmentButtonTextItem>,
    multiply: false,
  });
  @State sortOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '热门' },
      { text: '最新' },
      { text: '最早' },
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
  private suggestCache: Map<string, string[]> = new Map<string, string[]>();

  aboutToAppear(): void {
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
      safeToast(this.getUIContext(), '请输入关键词，或用 #标签 搜索');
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
      const only: SuggestionItem = { label: '搜索画师「' + kw + '」', query: kw, hint: '画师' };
      out.push(only);
      return out;
    }
    const low = kw.toLowerCase();
    this.realSuggestions.forEach((tag: string) => {
      const item: SuggestionItem = { label: '#' + tag, query: '#' + tag, hint: '相关标签' };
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
          const item: SuggestionItem = { label: q, query: q, hint: '标签' };
          out.push(item);
        }
      }
    });
    const direct: SuggestionItem = { label: '搜索「' + kw + '」', query: kw, hint: '搜索' };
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
    safeToast(this.getUIContext(), '已清空搜索历史');
  }

  // ---------- tag wall ----------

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
      return '不限';
    }
    if (level % 10000 === 0) {
      return Math.floor(level / 10000) + '万+';
    }
    if (level >= 10000) {
      return Math.floor(level / 1000) + '千+';
    }
    return level + '+';
  }

  private viewLabel(level: number): string {
    return level <= 0 ? '不限' : level + '+';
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
    this.loading = true;
    try {
      if (modeAt === 'works') {
        const result = await PixivService.searchFiltered(queryAt, reset ? 1 : this.page, sortAt, '', '', reset ? '' : this.nextUrl);
        if (token !== this.searchToken) {
          return;
        }
        if (result.error.length > 0 && result.items.length === 0) {
          this.error = result.error;
          if (reset) {
            this.items = [];
          }
        } else if (reset) {
          // 仅更新数据，不让整页列表在切换排序/重搜时销毁。
          this.items = result.items;
          this.page = result.nextPage;
          this.nextUrl = result.nextUrl;
          this.endReached = result.endReached;
        } else {
          const known = new Set<number>(this.items.map((i: Illust) => i.id));
          const merged: Illust[] = this.items.slice();
          result.items.forEach((item: Illust) => {
            if (!known.has(item.id)) {
              merged.push(item);
              known.add(item.id);
            }
          });
          this.items = merged;
          this.page = result.nextPage;
          this.nextUrl = result.nextUrl;
          this.endReached = result.endReached;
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
      if (token === this.searchToken) {
        this.error = '搜索失败，请检查网络后重试';
        if (modeAt === 'works') {
          this.items = [];
        } else if (modeAt === 'users') {
          this.users = [];
        } else {
          this.novels = [];
        }
      }
    } finally {
      if (token === this.searchToken) {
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
          Text('热门标签')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(Theme.textPrimary)
          Blank()
          if (this.tags.length > TAGS_COLLAPSED) {
            Row({ space: 2 }) {
              Text(this.tagsExpanded ? '收起' : '展开')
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
          Text('正在准备热门标签…').fontSize(12).fontColor(Theme.textMuted)
        }
        .width('100%')
      }
      Text('输入关键词，或用 #标签 精确搜索，例如：#猫 #女の子')
        .fontSize(12)
        .fontColor(Theme.textMuted)
        .width('100%')
        .margin({ top: 2 })
      if (this.history.length > 0) {
        Text('搜索历史（长按可删除）')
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
        Text('搜索历史')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.textPrimary)
        Blank()
        if (this.history.length > 0) {
          Text('清空')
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
        Text('暂无搜索历史')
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
                .padding({ top: 6, bottom: 6 })
                .onClick(() => {
                  this.query = kw;
                  this.submitSearch();
                })
              Row() {
                Icon({ name: ICON_CLOSE, iconSize: 12, color: Theme.textMuted })
              }
              .padding({ left: 6, right: 2, top: 4, bottom: 4 })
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
          Text('搜索建议')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(Theme.textPrimary)
          Blank()
          Text(this.mode === 'users' ? '画师暂无在线联想' : (this.realSuggestions.length > 0 ? '含 pixiv 相关标签' : '按回车直接搜索'))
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
      StatusHint({ text: '正在搜索…', loading: true })
    } else if (this.error.length > 0 && !this.hasVisibleResults()) {
      StatusHint({
        text: this.error,
        loading: false,
        onRetry: () => {
          this.doSearch(true);
        },
      })
    } else if (this.mode === 'works') {
      if (this.items.length === 0) {
        StatusHint({ text: '没有找到相关作品，换个关键词试试', loading: false })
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
            Button(this.loadingMore ? '加载中…' : '加载更多')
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
            Text('已经到底了').fontSize(12).fontColor(Theme.textMuted)
          }
        }
      }
    } else if (this.mode === 'users') {
      if (this.users.length === 0) {
        StatusHint({ text: '没有找到相关画师', loading: false })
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
        StatusHint({ text: '没有找到相关小说', loading: false })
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
          Button('加载下一页')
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
    Stack() {
      GlassBackground()
      Column() {
        // 顶栏容器仅承载布局；材质拆分到搜索框/分类组/排序组独立板块。
        Column() {
        if (!this.editing) {
          Row() {
            Text('搜索')
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.textPrimary)
          }
          .width('100%')
          .padding({ left: gridMargin(), right: gridMargin(), top: 14, bottom: 8 })
          // 出场一律 IDENTITY 瞬时移除：防止退出编辑态时标题/历史/取消残留半透叠影；
          // 进场仅位移不叠透明度，避免恢复浏览态时整页被淡入「洗白」。
          .transition(TransitionEffect.asymmetric(
            TransitionEffect.translate({ y: -8 }).animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut }),
            TransitionEffect.IDENTITY,
          ))
        }

        // HarmonyOS native Search bar
        Row({ space: 6 }) {
          Search({ value: $$this.query, placeholder: '搜索作品、画师或小说', controller: this.searchController })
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
            .searchButton(this.loading ? '搜索中' : '搜索', { fontSize: 14, fontColor: this.loading ? Theme.textMuted : Theme.accent })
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
            Text('取消')
              .fontSize(14)
              .fontColor(Theme.accent)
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
        .padding({ left: gridMargin(), right: gridMargin(), top: this.editing ? 14 : 0, bottom: 8 })
        .width('100%')
        .animation({ duration: SEARCH_TRANSITION_MS, curve: Curve.EaseOut })

        // Category switch (works / users / novels), sort only in browse/results mode.
        // 分类组与排序组为独立玻璃板块，内部使用官方 SegmentButton（系统胶囊分段控件，语义默认色）。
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
          .layoutWeight(1)
          .padding({ left: 4, right: 4, top: 3, bottom: 3 })
          .borderRadius(Radius.capsule)
          .border({ width: 1, color: Theme.cardBorder })
          .backgroundBlurStyle(this.headerBlurStyle(), { adaptiveColor: AdaptiveColor.DEFAULT, scale: this.headerBlurScale() })
          .backgroundColor(this.headerScrim())
          .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })

          if (this.mode === 'works' && !this.editing) {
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
            .width(216)
            .flexShrink(0)
            .padding({ left: 4, right: 4, top: 3, bottom: 3 })
            .borderRadius(Radius.capsule)
            .border({ width: 1, color: Theme.cardBorder })
            .backgroundBlurStyle(this.headerBlurStyle(), { adaptiveColor: AdaptiveColor.DEFAULT, scale: this.headerBlurScale() })
            .backgroundColor(this.headerScrim())
            .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })
          }
        }
        .padding({ left: gridMargin(), right: gridMargin(), bottom: 10 })
        .width('100%')
        }
        .width('100%')

        if (this.mode === 'works' && this.searched && !this.editing) {
          Column() {
            Column({ space: 6 }) {
              Row({ space: 8 }) {
                Row({ space: 4 }) {
                  Icon({ name: ICON_FILTER, iconSize: 14, color: Theme.textPrimary })
                  Text('筛选').fontSize(12).fontColor(Theme.textPrimary)
                }
                Text('收藏 ' + this.bookmarkLabel(this.minBookmarks) + ' · 浏览 ' + this.viewLabel(this.minViews))
                  .fontSize(12)
                  .fontColor(this.minBookmarks > 0 || this.minViews > 0 ? Theme.accent : Theme.textMuted)
                  .layoutWeight(1)
                Text(this.showFilter ? '收起' : '调整')
                  .fontSize(12)
                  .fontColor(Theme.accent)
                  .onClick(() => {
                    this.showFilter = !this.showFilter;
                  })
              }
              .width('100%')

              if (this.showFilter) {
                Text('收藏门槛（登录后生效）').fontSize(11).fontColor(Theme.textMuted).width('100%')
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

                Text('浏览量门槛（登录后生效）').fontSize(11).fontColor(Theme.textMuted).width('100%')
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

                Text('筛选结果不足时会自动往后翻页（最多 10 页）；混合关键词 + #标签时标签会逐条过滤。')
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
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
