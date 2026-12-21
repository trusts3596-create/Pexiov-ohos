import { promptAction } from '@kit.ArkUI';
import { AppState } from '../common/AppState';
import { Illust, Novel, PixivUser } from '../common/Types';
import { Route } from '../common/Router';
import { NavManager } from '../common/NavManager';
import { PixivService } from '../services/PixivService';
import { RecommendedTagItem, TagWallService } from '../services/TagWallService';
import { core } from '../common/Bridge';
import { GlassBackground, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { ImageLoader } from '../common/ImageLoader';
import { image } from '@kit.ImageKit';

interface SortChip {
  value: number;
  label: string;
}

interface SuggestionItem {
  label: string;
  query: string;
  hint: string;
}

const SORTS: SortChip[] = [
  { value: 0, label: '热门' },
  { value: 1, label: '最新' },
  { value: 2, label: '最早' },
];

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
        Image(this.avatar).width(44).height(44).borderRadius(22).objectFit(ImageFit.Cover)
      } else {
        Column() { Text('画').fontSize(12).fontColor(Theme.textSecondary) }
          .width(44).height(44).borderRadius(22).backgroundColor(Theme.glassStrong).justifyContent(FlexAlign.Center)
      }
      Column({ space: 2 }) {
        Text(this.user.name).fontSize(15).fontColor(Theme.textPrimary)
        Text('UID ' + this.user.userId).fontSize(11).fontColor(Theme.textSecondary)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text('›').fontSize(18).fontColor(Theme.textMuted)
    }
    .width('100%')
    .padding(12)
    .borderRadius(14)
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
        Image(this.cover).width(56).height(76).borderRadius(8).objectFit(ImageFit.Cover)
      } else {
        Column() { Text('小说').fontSize(11).fontColor(Theme.textSecondary) }
          .width(56).height(76).borderRadius(8).backgroundColor(Theme.glassStrong).justifyContent(FlexAlign.Center)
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
    .borderRadius(14)
    .backgroundColor(Theme.glass)
    .border({ width: 1, color: Theme.glassBorder })
    .onClick(() => {
      this.onTap(this.novel);
    })
  }
}

/** 热门标签墙卡片：首张作品缩略图 + 标签名。 */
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
          colors: [['#00000000', 0.35], ['#B3000000', 1.0]],
        })
      Text(this.item.tag)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .padding({ left: 10, right: 10, bottom: 10 })
    }
    .width('48.5%')
    .height(94)
    .borderRadius(14)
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
 * 搜索栏使用 HarmonyOS 原生 Search 组件：输入、清除（内置 cancelButton）、提交（onSubmit /
 * searchButton）、取消（退出编辑）、实时建议（本地历史 + 标签墙）、ArkUI 过渡动画。
 * 系统返回由 NavManager 的 "tab:search" 拦截器按「编辑中 -> 结果子页 -> 返回上一级」逐级消费。
 */
@Component
export struct SearchPage {
  onOpen: (route: Route) => void = () => {
  };
  @State query: string = '';
  @State editing: boolean = false;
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
  @State tagLimit: number = 8;
  @State tagsLoading: boolean = false;
  private searchController: SearchController = new SearchController();
  private backHandler: () => boolean = () => this.handleBackKey();

  aboutToAppear(): void {
    this.history = AppState.get().searchHistory.slice();
    this.minBookmarks = AppState.get().minBookmarks;
    this.minViews = AppState.get().minViews;
    this.loadTags();
    NavManager.setInterceptor('tab:search', this.backHandler);
  }

  aboutToDisappear(): void {
    NavManager.removeInterceptorIf('tab:search', this.backHandler);
  }

  /** Back priority inside search: exit editing -> leave results subpage -> not handled. */
  private handleBackKey(): boolean {
    if (this.editing) {
      this.editing = false;
      try {
        this.searchController.stopEditing();
      } catch (e) {
      }
      return true;
    }
    if (this.searched) {
      this.searched = false;
      return true;
    }
    return false;
  }

  private onEditChange(isEditing: boolean): void {
    this.editing = isEditing;
  }

  private submitSearch(value?: string): void {
    if (value !== undefined) {
      this.query = value;
    }
    if (this.query.trim().length === 0) {
      promptAction.showToast({ message: '请输入关键词，或用 #标签 搜索' });
      return;
    }
    this.editing = false;
    try {
      this.searchController.stopEditing();
    } catch (e) {
    }
    this.doSearch(true);
  }

  private cancelEditing(): void {
    this.editing = false;
    try {
      this.searchController.stopEditing();
    } catch (e) {
    }
    NavManager.hideKeyboard();
  }

  private currentSuggestions(): SuggestionItem[] {
    const kw = this.query.trim();
    if (kw.length === 0) {
      return [];
    }
    const low = kw.toLowerCase();
    const out: SuggestionItem[] = [];
    this.history.forEach((h: string) => {
      if (h.toLowerCase().includes(low) && out.length < 8) {
        const item: SuggestionItem = { label: h, query: h, hint: '历史' };
        out.push(item);
      }
    });
    this.tags.forEach((t: RecommendedTagItem) => {
      if (t.tag.toLowerCase().includes(low) && out.length < 8) {
        const item: SuggestionItem = { label: '#' + t.tag, query: '#' + t.tag, hint: '标签' };
        out.push(item);
      }
    });
    return out;
  }

  private pickSuggestion(item: SuggestionItem): void {
    this.query = item.query;
    this.submitSearch();
  }

  private async loadTags(): Promise<void> {
    if (this.tagsLoading) {
      return;
    }
    this.tagsLoading = true;
    const items = await TagWallService.load(Math.max(this.tagLimit, 18));
    this.tagsLoading = false;
    this.tags = items.slice(0, this.tagLimit);
    let missing = 0;
    items.forEach((item: RecommendedTagItem) => {
      if (item.coverUrl.length === 0) {
        missing++;
      }
    });
    if (missing > 0) {
      setTimeout(() => {
        TagWallService.fillMissing(items).then((filled: RecommendedTagItem[]) => {
          this.tags = filled.slice(0, this.tagLimit);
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

  private async doSearch(reset: boolean): Promise<void> {
    if (this.query.trim().length === 0) {
      return;
    }
    if (reset) {
      this.page = 1;
      this.nextUrl = '';
      this.endReached = false;
      this.items = [];
      this.novels = [];
      this.users = [];
      this.error = '';
      this.searched = true;
      await AppState.get().addSearchHistory(this.query.trim());
      this.history = AppState.get().searchHistory.slice();
    }
    if (this.mode === 'works' && !reset && this.endReached) {
      return;
    }
    this.loading = true;
    try {
      if (this.mode === 'works') {
        const result = await PixivService.searchFiltered(this.query, reset ? 1 : this.page, this.sort, '', '', reset ? '' : this.nextUrl);
        if (result.error.length > 0 && result.items.length === 0) {
          this.error = result.error;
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
      } else if (this.mode === 'users') {
        this.users = await PixivService.searchUsers(this.query);
        if (PixivService.lastError.length > 0 && this.users.length === 0) {
          this.error = PixivService.lastError;
        }
      } else {
        this.novels = await PixivService.novelSearch(this.query, this.page);
        if (PixivService.lastError.length > 0 && this.novels.length === 0) {
          this.error = PixivService.lastError;
        }
      }
    } finally {
      this.loading = false;
    }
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
          if (this.tagLimit < 18) {
            Text('显示更多')
              .fontSize(12)
              .fontColor(Theme.accent)
              .onClick(() => {
                this.tagLimit = 18;
                this.loadTags();
              })
          }
        }
        .width('100%')

        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
          ForEach(this.tags, (item: RecommendedTagItem) => {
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
        .margin({ top: 6 })
      if (this.history.length > 0) {
        Text('搜索历史（长按可删除）')
          .fontSize(12)
          .fontColor(Theme.textSecondary)
          .width('100%')
          .margin({ top: 6 })
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.history, (kw: string) => {
            Text(kw)
              .fontSize(12)
              .fontColor(Theme.textPrimary)
              .backgroundColor(Theme.glass)
              .border({ width: 1, color: Theme.glassBorder })
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(12)
              .margin({ right: 8, bottom: 8 })
              .onClick(() => {
                this.query = kw;
                this.submitSearch();
              })
              .gesture(LongPressGesture().onAction(async () => {
                await AppState.get().removeSearchHistory(kw);
                this.history = AppState.get().searchHistory.slice();
              }))
          }, (kw: string, idx: number) => kw + '_' + idx)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding({ top: 8 })
    .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut }))
  }

  @Builder
  suggestionArea() {
    Column({ space: 6 }) {
      ForEach(this.currentSuggestions(), (s: SuggestionItem) => {
        Row({ space: 10 }) {
          Text(s.hint)
            .fontSize(11)
            .fontColor(Theme.accent)
            .width(32)
          Text(s.label)
            .fontSize(14)
            .fontColor(Theme.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text('›')
            .fontSize(16)
            .fontColor(Theme.textMuted)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 11, bottom: 11 })
        .borderRadius(12)
        .backgroundColor(Theme.glass)
        .border({ width: 1, color: Theme.glassBorder })
        .onClick(() => {
          this.pickSuggestion(s);
        })
      }, (s: SuggestionItem, idx: number) => s.hint + '_' + s.label + '_' + idx)
      if (this.currentSuggestions().length === 0) {
        Text('按回车或点「搜索」查找「' + this.query.trim() + '」')
          .fontSize(12)
          .fontColor(Theme.textMuted)
          .width('100%')
          .padding({ top: 8, left: 4 })
      }
    }
    .width('100%')
    .padding({ top: 8 })
    .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 8 }))
      .animation({ duration: 160, curve: Curve.EaseOut }))
  }

  @Builder
  resultsArea() {
    if (this.loading) {
      StatusHint({ text: '正在搜索…', loading: true })
    } else if (this.error.length > 0) {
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
            onTap: (illust: Illust) => {
              this.onOpen(new Route('detail', illust));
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
      if (this.query.trim().length > 0) {
        this.suggestionArea()
      } else {
        this.idleArea()
      }
    } else if (!this.searched) {
      this.idleArea()
    } else {
      Column() {
        this.resultsArea()
      }
      .width('100%')
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 }))
        .animation({ duration: 200, curve: Curve.EaseOut }))
    }
  }

  build() {
    Stack() {
      GlassBackground()
      Column() {
        Row() {
          Text('搜索')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.textPrimary)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 8 })

        // HarmonyOS native Search bar
        Row({ space: 6 }) {
          Search({ value: $$this.query, placeholder: '搜索作品、画师或小说', controller: this.searchController })
            .layoutWeight(1)
            .height(42)
            .backgroundColor(Theme.glass)
            .borderRadius(21)
            .border({ width: 1, color: this.editing ? Theme.accent : Theme.glassBorder })
            .placeholderColor(Theme.textMuted)
            .placeholderFont({ size: 15 })
            .textFont({ size: 15, weight: FontWeight.Regular })
            .fontColor(Theme.textPrimary)
            .caretStyle({ color: Theme.accent, width: 2 })
            .searchIcon({ size: 18, color: Theme.textSecondary })
            .cancelButton({ style: CancelButtonStyle.INPUT, icon: { size: 16, color: Theme.textSecondary } })
            .searchButton('搜索', { fontSize: 14, fontColor: Theme.accent })
            .enterKeyType(EnterKeyType.Search)
            .enableKeyboardOnFocus(true)
            .onChange((value: string) => {
              this.query = value;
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
              .padding({ left: 6, right: 6, top: 8, bottom: 8 })
              .transition(TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseOut }))
              .onClick(() => {
                this.cancelEditing();
              })
          }
        }
        .padding({ left: 16, right: 16, bottom: 8 })
        .width('100%')

        Row({ space: 8 }) {
          ForEach(['works', 'users', 'novels'], (m: string) => {
            Text(m === 'works' ? '作品' : (m === 'users' ? '画师' : '小说'))
              .fontSize(12)
              .fontColor(this.mode === m ? Color.White : Theme.textSecondary)
              .backgroundColor(this.mode === m ? Theme.accentStrong : Theme.glass)
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .borderRadius(14)
              .onClick(() => {
                this.mode = m;
                this.page = 1;
                if (this.searched) {
                  this.doSearch(true);
                }
              })
          }, (m: string) => m)

          if (this.mode === 'works') {
            Blank()
            ForEach(SORTS, (s: SortChip) => {
              Text(s.label)
                .fontSize(12)
                .fontColor(this.sort === s.value ? Theme.accent : Theme.textSecondary)
                .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                .onClick(() => {
                  this.sort = s.value;
                  if (this.searched) {
                    this.doSearch(true);
                  }
                })
            }, (s: SortChip) => '' + s.value)
          }
        }
        .padding({ left: 16, right: 16, bottom: 8 })
        .width('100%')

        if (this.mode === 'works' && this.searched && !this.editing) {
          Column() {
            Column({ space: 6 }) {
              Row({ space: 8 }) {
                Text('筛选').fontSize(12).fontColor(Theme.textPrimary)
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
                      .borderRadius(12)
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
                      .borderRadius(12)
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
            .borderRadius(14)
            .backgroundColor(Theme.glass)
            .border({ width: 1, color: Theme.glassBorder })
          }
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 8 })
        }

        Scroll() {
          Column() {
            this.resultArea()
          }
          .padding({ left: 16, right: 16, bottom: 20 })
          .width('100%')
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .width('100%')
        .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
