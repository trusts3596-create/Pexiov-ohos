import { Radius } from '../common/Radius';
import { image } from '@kit.ImageKit';
import { AppState } from '../common/AppState';
import { emptyIllust } from '../common/Defaults';
import { NavManager } from '../common/NavManager';
import { Illust } from '../common/Types';
import { Route, ROUTE_ACTOR, ROUTE_VIEWER } from '../common/Router';
import { HeroAnchor } from '../common/Hero';
import { Haptics } from '../common/Haptics';
import { Motion } from '../common/Motion';
import { PixivService, BookmarkTagState } from '../services/PixivService';
import { AuthService } from '../services/AuthService';
import { DownloadManager } from '../services/DownloadManager';
import { ImageLoader } from '../common/ImageLoader';
import { Theme } from '../components/Glass';
import { Icon, ICON_CLOSE, ICON_DOWNLOAD, ICON_FAVORITES, ICON_FAVORITES_FILL } from '../components/Icon';
import { core } from '../common/Bridge';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';
import { I18n } from '../common/I18n';

/** 作品详情：原图查看、多图浏览、本地星标 + 账号收藏同步、下载、相关推荐、屏蔽。 */
@Component
export struct DetailPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('windowWidthVp') windowWidthVp: number = 0;
  @StorageProp('windowHeightVp') windowHeightVp: number = 800;
  @StorageProp('heroExitDim') heroExitDim: number = 1;
  @StorageProp('heroFallback') heroFallback: number = 0;
  seed: Illust = emptyIllust();
  heroId: string = '';
  onOpen: (route: Route) => void = () => {
  };
  onBack: () => void = () => {
  };
  @State heroDim: number = 1;
  @State heroScale: number = 1;
  @State illust: Illust = emptyIllust();
  @State related: Illust[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State cover: image.PixelMap | undefined = undefined;
  @State coverRatio: number = 0;
  @State coverLoading: boolean = true;
  @State coverFailed: boolean = false;
  @State favorite: boolean = false;
  @State syncing: boolean = false;
  @State downloading: boolean = false;

  // pixiv account bookmark editor (public/private visibility, tags, delete)
  @State beOpen: boolean = false;
  @State beLoading: boolean = false;
  @State beError: string = '';
  @State beSaved: boolean = false;
  @State beVisibility: string = 'private';
  @State beTags: string[] = [];
  @State beSuggestions: string[] = [];
  @State beDraft: string = '';
  @State beSaving: boolean = false;
  @State beConfirmDelete: boolean = false;
  private overlayCloser: () => void = () => {
    this.beOpen = false;
  };
  /** 当前 pin 住的封面 URL：防 ImageLoader 淘汰已上屏的 PixelMap。 */
  private pinnedUrl: string = '';
  private disposed: boolean = false;
  private coverToken: number = 0;
  private historyPending: Illust | undefined = undefined;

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

  aboutToAppear(): void {
    this.disposed = false;
    this.illust = this.seed;
    this.historyPending = this.seed;
    this.initCoverRatio(this.seed);
    this.favorite = AppState.get().isFavorite(this.seed.id);
    if (this.heroId.length > 0) {
      HeroAnchor.enterCover(this.geoId());
    }
    this.loadCover(this.seed);
    this.load();
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.coverToken++;
    this.switchPin('');
    // 浏览历史回填延后到退场动画结束，且整次详情只合并写入一次，避免打断主列表/转场。
    const pending = this.historyPending;
    this.historyPending = undefined;
    if (pending !== undefined) {
      setTimeout(() => {
        AppState.get().addHistory(pending);
      }, Motion.HERO_EXIT_MS + 260);
    }
    if (this.heroId.length > 0) {
      HeroAnchor.leaveCover(this.geoId());
    }
    NavManager.unregisterOverlayIf('bookmark-editor', this.overlayCloser);
  }

  private geoId(): string {
    return this.heroId.length > 0 ? this.heroId : 'detail_solo_' + this.illust.id;
  }

  private initCoverRatio(a: Illust): void {
    if (a.width > 0 && a.height > 0) {
      this.coverRatio = Math.max(0.55, Math.min(1.9, a.width / a.height));
    }
  }

  /** 详情主图适配框：宽屏上限 760vp 居中、横屏保底高度避免压成扁条、按真实比例由 Cover 满铺圆角框。 */
  private coverBoxWidth(): number {
    return this.windowWidthVp > 0 ? Math.min(this.windowWidthVp - 32, 760) : 0;
  }

  private coverMaxHeight(): number {
    return this.windowHeightVp > 0 && this.windowHeightVp < 520 ? Math.max(this.windowHeightVp * 0.62, 250) : 520;
  }

  private coverHeight(): number {
    const boxW = this.coverBoxWidth();
    if (boxW <= 0 || this.coverRatio <= 0) {
      return 0;
    }
    const maxH = this.coverMaxHeight();
    const minH = Math.min(250, maxH);
    return Math.max(Math.min(boxW / this.coverRatio, maxH), minH);
  }

  private coverWidth(): number {
    const boxW = this.coverBoxWidth();
    if (boxW <= 0 || this.coverRatio <= 0) {
      return 0;
    }
    const maxH = this.coverMaxHeight();
    const minH = Math.min(250, maxH);
    const ideal = boxW / this.coverRatio;
    if (ideal < minH) {
      return boxW;
    }
    return Math.min(boxW, this.coverHeight() * this.coverRatio);
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      const detail = await PixivService.illustDetail(this.illust.id);
      if (detail !== undefined) {
        // Web detail carries full metadata; keep list fields when missing.
        const merged: Illust = detail;
        merged.id = this.illust.id > 0 ? this.illust.id : detail.id;
        merged.coverUrl = detail.coverUrl.length > 0 ? detail.coverUrl : this.illust.coverUrl;
        merged.thumbUrl = detail.thumbUrl.length > 0 ? detail.thumbUrl : this.illust.thumbUrl;
        merged.userId = this.illust.userId > 0 && detail.userId === 0 ? this.illust.userId : detail.userId;
        merged.userName = detail.userName.length > 0 ? detail.userName : this.illust.userName;
        merged.pageCount = detail.pageCount > 1 ? detail.pageCount : this.illust.pageCount;
        merged.masterUrl = detail.masterUrl.length > 0 ? detail.masterUrl : this.illust.masterUrl;
        merged.pageUrls = detail.pageUrls.length > 0 ? detail.pageUrls : this.illust.pageUrls;
        merged.ratingLabel = detail.ratingLabel !== null ? detail.ratingLabel : this.illust.ratingLabel;
        merged.pageLabel = detail.pageLabel !== null ? detail.pageLabel : this.illust.pageLabel;
        merged.isUgoira = detail.isUgoira || this.illust.isUgoira;
        merged.isManga = detail.isManga || this.illust.isManga;
        merged.type = detail.type > 0 ? detail.type : this.illust.type;
        merged.typeLabel = detail.typeLabel;
        this.illust = merged;
        this.favorite = AppState.get().isFavorite(merged.id);
        this.initCoverRatio(merged);
        this.loadCover(merged);
        this.historyPending = merged;
      } else if (PixivService.lastError.length > 0) {
        this.error = PixivService.lastError;
      }
    } finally {
      this.loading = false;
    }
    const rel = await PixivService.related(this.illust.id);
    this.related = rel.filter((item: Illust) => item.id !== this.illust.id).slice(0, 12);
  }

  private loadCover(illust: Illust): void {
    const url = illust.masterUrl.length > 0 ? illust.masterUrl : (illust.coverUrl.length > 0 ? illust.coverUrl : illust.thumbUrl);
    if (url.length === 0) {
      return;
    }
    const token = ++this.coverToken;
    const cached = ImageLoader.peek(url);
    if (cached !== undefined) {
      this.cover = cached;
      this.switchPin(url);
      this.coverLoading = false;
      this.coverFailed = false;
    } else if (this.cover === undefined) {
      this.coverLoading = true;
      this.coverFailed = false;
    }
    ImageLoader.load(url).then((pm: image.PixelMap | undefined) => {
      if (this.disposed || token !== this.coverToken) {
        return;
      }
      if (pm !== undefined) {
        if (pm !== this.cover) {
          this.cover = pm;
        }
        this.switchPin(url);
        this.coverLoading = false;
        this.coverFailed = false;
      } else if (this.cover === undefined) {
        this.coverLoading = false;
        this.coverFailed = true;
      }
    });
  }

  private imageUrl(): string {
    const a = this.illust;
    if (a.masterUrl.length > 0) {
      return a.masterUrl;
    }
    if (a.coverUrl.length > 0) {
      return a.coverUrl;
    }
    return a.thumbUrl;
  }

  private async toggleFavorite(): Promise<void> {
    Haptics.light();
    const next = await AppState.get().toggleLocalFavorite(this.illust);
    this.favorite = next;
    safeToast(this.getUIContext(), next ? I18n.t('detail_star_added', '已加入本地星标') : I18n.t('detail_star_removed', '已移除本地星标'));
    // 已登录时同步账号收藏（新收藏默认私密，与上游一致）；失败不回退本地状态。
    if (AuthService.loggedIn) {
      this.syncing = true;
      if (next) {
        // 已有账号收藏时不要覆盖其可见性与标签，提示改用「收藏设置」。
        const existing = await PixivService.bookmarkDetail(this.illust.id);
        if (existing !== undefined && existing.isBookmarked) {
          this.syncing = false;
          safeToast(this.getUIContext(), I18n.t('detail_bookmark_exists', '账号收藏已存在，可在「收藏设置」中修改'));
          return;
        }
      } else {
        // 公开收藏可能带标签，不随本地星标一并删除。
        const existing = await PixivService.bookmarkDetail(this.illust.id);
        if (existing !== undefined && existing.isBookmarked) {
          this.syncing = false;
          safeToast(this.getUIContext(), I18n.t('detail_star_removed_account_kept', '已移除本地星标；账号收藏保留，可在「收藏设置」中删除'));
          return;
        }
      }
      const result = await PixivService.changeBookmark(this.illust.id, next ? 'private' : '', '');
      this.syncing = false;
      safeToast(this.getUIContext(), result.ok ? (next ? I18n.t('detail_synced_private', '已同步为私密收藏') : I18n.t('detail_account_removed', '已从账号收藏移除')) : I18n.tf('detail_account_sync_failed', '账号同步失败：%s', result.message));
    }
  }

  // ---------- pixiv 收藏设置（标签 / 可见性 / 删除） ----------

  private closeBookmarkEditor(): void {
    NavManager.unregisterOverlay('bookmark-editor');
    this.beOpen = false;
  }

  private async openBookmarkEditor(): Promise<void> {
    if (!AuthService.loggedIn) {
      safeToast(this.getUIContext(), I18n.t('detail_need_login_pixiv', '请先登录 pixiv 账号'));
      return;
    }
    this.beOpen = true;
    NavManager.registerOverlay('bookmark-editor', this.overlayCloser);
    this.beLoading = true;
    this.beError = '';
    this.beConfirmDelete = false;
    this.beDraft = '';
    this.beSaved = false;
    this.beVisibility = 'private';
    this.beTags = [];
    this.beSuggestions = this.illust.tags.slice();
    const detail = await PixivService.bookmarkDetail(this.illust.id);
    this.beLoading = false;
    if (detail === undefined) {
      this.beError = I18n.t('detail_bookmark_load_failed', '无法读取收藏详情，请稍后重试');
      return;
    }
    this.beSaved = detail.isBookmarked;
    this.beVisibility = detail.restrict === 'public' ? 'public' : 'private';
    // is_registered marks the user's saved bookmark tags; the rest are suggestions (upstream parseDetail).
    this.beTags = detail.tags.filter((t: BookmarkTagState) => t.registered).map((t: BookmarkTagState) => t.name);
    const suggestions: string[] = [];
    detail.tags.forEach((t: BookmarkTagState) => {
      if (suggestions.indexOf(t.name) < 0) {
        suggestions.push(t.name);
      }
    });
    this.illust.tags.forEach((tag: string) => {
      if (suggestions.indexOf(tag) < 0) {
        suggestions.push(tag);
      }
    });
    this.beSuggestions = suggestions;
  }

  private draftTokens(): string[] {
    const out: string[] = [];
    this.beDraft.split(new RegExp('[\\s,，]+')).forEach((tok: string) => {
      const t = tok.trim();
      if (t.length > 0 && out.indexOf(t) < 0) {
        out.push(t);
      }
    });
    return out;
  }

  private addDraftTags(): void {
    const next = this.beTags.slice();
    this.draftTokens().forEach((tag: string) => {
      if (next.indexOf(tag) < 0) {
        next.push(tag);
      }
    });
    this.beTags = next;
    this.beDraft = '';
  }

  private toggleBookmarkTag(tag: string): void {
    if (this.beTags.indexOf(tag) >= 0) {
      this.beTags = this.beTags.filter((t: string) => t !== tag);
    } else {
      this.beTags = this.beTags.concat([tag]);
    }
  }

  private suggestedTags(): string[] {
    return this.beSuggestions;
  }

  private async saveBookmarkEditor(): Promise<void> {
    if (this.beSaving) {
      return;
    }
    const merged = this.beTags.slice();
    this.draftTokens().forEach((tag: string) => {
      if (merged.indexOf(tag) < 0) {
        merged.push(tag);
      }
    });
    this.beSaving = true;
    const result = await PixivService.changeBookmark(this.illust.id, this.beVisibility, merged.join(' '));
    this.beSaving = false;
    if (!result.ok) {
      safeToast(this.getUIContext(), I18n.tf('detail_save_failed', '保存失败：%s', result.message));
      return;
    }
    this.closeBookmarkEditor();
    safeToast(this.getUIContext(), this.beVisibility === 'public' ? I18n.t('detail_saved_public', '已保存为公开收藏') : I18n.t('detail_saved_private', '已保存为私密收藏'));
  }

  private async deleteAccountBookmark(): Promise<void> {
    if (this.beSaving) {
      return;
    }
    this.beSaving = true;
    const result = await PixivService.changeBookmark(this.illust.id, '', '');
    this.beSaving = false;
    if (!result.ok) {
      safeToast(this.getUIContext(), I18n.tf('detail_delete_failed', '删除失败：%s', result.message));
      return;
    }
    this.closeBookmarkEditor();
    safeToast(this.getUIContext(), I18n.t('detail_bookmark_deleted', '已从 pixiv 删除收藏'));
  }

  private async downloadAll(): Promise<void> {
    this.downloading = true;
    const pages: number[] = [];
    const count = Math.max(1, this.illust.pageUrls.length > 0 ? this.illust.pageUrls.length : this.illust.pageCount);
    for (let i = 0; i < count; i++) {
      pages.push(i);
    }
    const added = await DownloadManager.enqueueIllust(this.illust, pages);
    this.downloading = false;
    safeToast(this.getUIContext(), added > 0 ? I18n.tf('detail_download_queued', '已加入下载队列 %d 项', added) : I18n.t('detail_download_exists', '已在队列中'));
  }

  private async mute(kind: string, value: string, label: string): Promise<void> {
    await AppState.get().toggleMute(kind, value, label);
    safeToast(this.getUIContext(), AppState.get().isMuted(kind, kind === 'tag' ? value.trim().toLowerCase() : value.trim()) ? I18n.t('detail_muted', '已屏蔽，可到设置中解除') : I18n.t('detail_unmuted', '已取消屏蔽'));
  }

  @Builder
  bookmarkEditor() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Theme.scrim)
        .onClick(() => {
          if (!this.beSaving) {
            this.closeBookmarkEditor();
          }
        })
      Scroll() {
        Column({ space: 10 }) {
          Text(I18n.t('detail_bookmark_settings', 'pixiv 收藏设置'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.textPrimary)
            .width('100%')
          Text(this.illust.title.length > 0 ? this.illust.title : ('PID ' + this.illust.id))
            .fontSize(12)
            .fontColor(Theme.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          if (this.beLoading) {
            Column({ space: 8 }) {
              LoadingProgress().width(26).height(26).color(Theme.accent)
              Text(I18n.t('detail_bookmark_loading', '正在读取收藏详情…')).fontSize(12).fontColor(Theme.textSecondary)
            }
            .width('100%')
            .padding({ top: 16, bottom: 16 })
          } else if (this.beError.length > 0) {
            Text(this.beError).fontSize(12).fontColor(Theme.danger).width('100%')
            Button(I18n.t('common_retry', '重试'))
              .fontSize(12)
              .width('100%')
              .backgroundColor(Theme.glassStrong)
              .fontColor(Theme.textPrimary)
              .onClick(() => {
                this.openBookmarkEditor();
              })
          } else {
            Row({ space: 8 }) {
              Text(I18n.t('detail_bookmark_private', '私密'))
                .fontSize(13)
                .fontColor(this.beVisibility === 'private' ? Theme.textContrary : Theme.textSecondary)
                .backgroundColor(this.beVisibility === 'private' ? Theme.accentStrong : Theme.glass)
                .padding({ left: 16, right: 16, top: 8, bottom: 8 })
                .borderRadius(Radius.capsule)
                .onClick(() => {
                  this.beVisibility = 'private';
                })
              Text(I18n.t('detail_bookmark_public', '公开'))
                .fontSize(13)
                .fontColor(this.beVisibility === 'public' ? Theme.textContrary : Theme.textSecondary)
                .backgroundColor(this.beVisibility === 'public' ? Theme.accentStrong : Theme.glass)
                .padding({ left: 16, right: 16, top: 8, bottom: 8 })
                .borderRadius(Radius.capsule)
                .onClick(() => {
                  this.beVisibility = 'public';
                })
              Text(this.beVisibility === 'public' ? I18n.t('detail_visibility_public_hint', '其他人可看到这条收藏') : I18n.t('detail_visibility_private_hint', '仅自己可见'))
                .fontSize(11)
                .fontColor(Theme.textMuted)
                .layoutWeight(1)
            }
            .width('100%')
            .margin({ top: 4 })

            Row({ space: 8 }) {
              TextInput({ placeholder: I18n.t('detail_bookmark_tags_placeholder', '收藏标签（空格分隔）'), text: this.beDraft })
                .layoutWeight(1)
                .height(38)
                .backgroundColor(Theme.glass)
                .borderRadius(Radius.small)
                .onChange((value: string) => {
                  this.beDraft = value;
                })
              Button(I18n.t('detail_add_tag', '添加'))
                .fontSize(12)
                .height(38)
                .backgroundColor(Theme.glassStrong)
                .fontColor(Theme.textPrimary)
                .onClick(() => {
                  this.addDraftTags();
                })
            }
            .width('100%')

            if (this.beTags.length > 0) {
              Text(I18n.t('detail_bookmark_selected_tags', '已选标签（点击移除）')).fontSize(11).fontColor(Theme.textMuted).width('100%')
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.beTags, (tag: string) => {
                  Row({ space: 4 }) {
                    Text(tag)
                      .fontSize(12)
                      .fontColor(Theme.accent)
                    Icon({ name: ICON_CLOSE, iconSize: 11, color: Theme.accent })
                  }
                  .padding({ left: 10, right: 8, top: 5, bottom: 5 })
                  .borderRadius(Radius.capsule)
                  .backgroundColor(Theme.glass)
                  .margin({ right: 6, bottom: 6 })
                  .onClick(() => {
                    this.toggleBookmarkTag(tag);
                  })
                }, (tag: string) => 'sel_' + tag)
              }
              .width('100%')
            }

            if (this.suggestedTags().length > 0) {
              Text(I18n.t('detail_bookmark_suggested_tags', '作品标签（点击添加）')).fontSize(11).fontColor(Theme.textMuted).width('100%')
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.suggestedTags(), (tag: string) => {
                  Text(this.beTags.indexOf(tag) >= 0 ? tag + ' ✓' : '+ ' + tag)
                    .fontSize(12)
                    .fontColor(this.beTags.indexOf(tag) >= 0 ? Theme.accent : Theme.textSecondary)
                    .backgroundColor(Theme.glass)
                    .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                    .borderRadius(Radius.capsule)
                    .margin({ right: 6, bottom: 6 })
                    .onClick(() => {
                      this.toggleBookmarkTag(tag);
                    })
                }, (tag: string) => 'sug_' + tag)
              }
              .width('100%')
            }

            if (this.beConfirmDelete) {
              Text(I18n.t('detail_bookmark_delete_confirm', '确定从 pixiv 删除这条收藏及其标签？'))
                .fontSize(12)
                .fontColor(Theme.danger)
                .width('100%')
              Row({ space: 8 }) {
                Button(this.beSaving ? I18n.t('detail_deleting', '删除中…') : I18n.t('detail_confirm_delete', '确认删除'))
                  .fontSize(13)
                  .layoutWeight(1)
                  .backgroundColor(Theme.danger)
                  .fontColor(Theme.textContrary)
                  .enabled(!this.beSaving)
                  .onClick(() => {
                    this.deleteAccountBookmark();
                  })
                Button(I18n.t('common_back', '返回'))
                  .fontSize(13)
                  .layoutWeight(1)
                  .backgroundColor(Theme.glass)
                  .fontColor(Theme.textPrimary)
                  .onClick(() => {
                    this.beConfirmDelete = false;
                  })
              }
              .width('100%')
            } else {
              Button(this.beSaving ? I18n.t('detail_saving', '保存中…') : (this.beVisibility === 'public' ? I18n.t('detail_save_public_bookmark', '保存为公开收藏') : I18n.t('detail_save_private_bookmark', '保存为私密收藏')))
                .fontSize(13)
                .width('100%')
                .backgroundColor(Theme.accentStrong)
                .enabled(!this.beSaving)
                .onClick(() => {
                  this.saveBookmarkEditor();
                })
              if (this.beSaved) {
                Button(I18n.t('detail_delete_account_bookmark', '删除账号收藏'))
                  .fontSize(13)
                  .width('100%')
                  .backgroundColor(Theme.glass)
                  .fontColor(Theme.danger)
                  .enabled(!this.beSaving)
                  .onClick(() => {
                    this.beConfirmDelete = true;
                  })
              }
            }
            Button(I18n.t('common_cancel', '取消'))
              .fontSize(13)
              .width('100%')
              .backgroundColor(Theme.glass)
              .fontColor(Theme.textSecondary)
              .enabled(!this.beSaving)
              .onClick(() => {
                this.closeBookmarkEditor();
              })
          }
        }
        .padding(16)
        .width('100%')
        .borderRadius(Radius.medium)
        .backgroundColor(Theme.panel)
        .border({ width: 1, color: Theme.glassBorder })
      }
      .width('88%')
      .constraintSize({ maxHeight: '78%' })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Stack() {
      Column() {
      Scroll() {
        Column({ space: 12 }) {
          Stack({ alignContent: Alignment.BottomEnd }) {
            if (this.cover !== undefined) {
              Image(this.cover)
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Cover)
                .onClick(() => {
                  this.onOpen(new Route(ROUTE_VIEWER, this.illust, undefined, undefined, undefined, this.heroId));
                })
            } else {
              Column() {
                if (this.loading || this.coverLoading || !this.coverFailed) {
                  LoadingProgress().width(32).height(32).color(Theme.accent)
                } else {
                  // 失败态：文案走多语言 + 占位区点一下直接重试（不必再去找「看图」）。
                  Column({ space: 6 }) {
                    Text(this.error.length > 0 ? this.error : I18n.t('error_image_load', '图片加载失败'))
                      .fontSize(12)
                      .fontColor(Theme.textSecondary)
                    Text(I18n.t('error_image_retry', '点击重试'))
                      .fontSize(11)
                      .fontColor(Theme.accent)
                  }
                  .onClick(() => {
                    this.coverFailed = false;
                    this.loadCover(this.illust);
                  })
                }
              }
              .width('100%')
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .backgroundColor(Theme.glass)
            }
            if (this.illust.pageLabel !== null || this.illust.ratingLabel !== null) {
              Row({ space: 6 }) {
                if (this.illust.ratingLabel !== null) {
                  Text(this.illust.ratingLabel).fontSize(11).fontColor(Color.White)
                    .backgroundColor('#CCFF5C7A').padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(Radius.badge)
                }
                if (this.illust.pageLabel !== null) {
                  Text(this.illust.pageLabel).fontSize(11).fontColor(Color.White)
                    .backgroundColor('#99000000').padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(Radius.badge)
                }
              }
              .padding(10)
            }
            // 顶层描边覆盖层：Stack 自身 border 会被满铺 Image 覆盖，画在子节点之上圆角边界才可见。
            Column()
              .width('100%')
              .height('100%')
              .borderRadius(Radius.medium)
              .border({ width: Theme.mediaBorderWidth, color: Theme.mediaBorder })
              .hitTestBehavior(HitTestMode.None)
          }
          .width(this.coverWidth() > 0 ? this.coverWidth() : '100%')
          .height(this.coverHeight() > 0 ? this.coverHeight() : 260)
          .borderRadius(Radius.medium)
          .clip(true)

          Text(this.illust.title.length > 0 ? this.illust.title : I18n.t('detail_untitled', '未命名作品'))
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.textPrimary)
            .width('100%')

          Row({ space: 8 }) {
            Text(this.illust.userName.length > 0 ? this.illust.userName : I18n.t('detail_unknown_artist', '未知画师'))
              .fontSize(13)
              .fontColor(Theme.accent)
              .onClick(() => {
                if (this.illust.userId > 0) {
                  this.onOpen(new Route(ROUTE_ACTOR, undefined, undefined, this.illust.userId));
                }
              })
            if (this.illust.userId > 0) {
              Text(I18n.t('detail_mute_artist', '屏蔽画师'))
                .fontSize(11)
                .fontColor(Theme.textMuted)
                .onClick(() => {
                  this.mute('user', '' + this.illust.userId, this.illust.userName);
                })
            }
            Blank()
            Row({ space: 3 }) {
              Icon({ name: ICON_FAVORITES, iconSize: 13, color: Theme.accent2 })
              Text('' + this.illust.bookmarkCount)
                .fontSize(12)
                .fontColor(Theme.accent2)
            }
          }
          .width('100%')

          Row({ space: 14 }) {
            Text(I18n.tf('detail_views', '浏览 %d', this.illust.viewCount)).fontSize(12).fontColor(Theme.textSecondary)
            Text(I18n.tf('detail_likes', '点赞 %d', this.illust.likeCount)).fontSize(12).fontColor(Theme.textSecondary)
            Text(this.illust.createDateLabel).fontSize(12).fontColor(Theme.textSecondary)
          }
          .width('100%')

          if (this.illust.tags.length > 0) {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.illust.tags, (tag: string) => {
                Text('#' + tag)
                  .fontSize(12)
                  .fontColor(AppState.get().isMuted('tag', tag.toLowerCase()) ? Theme.textMuted : Theme.textPrimary)
                  .backgroundColor(Theme.glass)
                  .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                  .borderRadius(Radius.capsule)
                  .margin({ right: 6, bottom: 6 })
                  .gesture(LongPressGesture().onAction(() => {
                    this.mute('tag', tag, tag);
                  }))
              }, (tag: string) => tag)
            }
            .width('100%')
          }

          // Actions
          Row({ space: 8 }) {
            Button(I18n.t('detail_viewer_multi', '看图 / 多图'))
              .fontSize(13)
              .layoutWeight(1)
              .backgroundColor(Theme.accentStrong)
              .onClick(() => {
                this.onOpen(new Route(ROUTE_VIEWER, this.illust, undefined, undefined, undefined, this.heroId));
              })
            Button() {
              Row({ space: 4 }) {
                Icon({
                  name: this.favorite ? ICON_FAVORITES_FILL : ICON_FAVORITES,
                  iconSize: 14,
                  color: this.favorite ? Theme.accent : Theme.textPrimary,
                })
                Text(this.syncing ? I18n.t('detail_syncing', '同步中…') : (this.favorite ? I18n.t('detail_saved', '已收藏') : I18n.t('detail_save', '收藏')))
                  .fontSize(13)
                  .fontColor(this.favorite ? Theme.accent : Theme.textPrimary)
              }
            }
            .height(40)
            .padding({ left: 6, right: 6 })
            .layoutWeight(1)
            .backgroundColor(Theme.glassStrong)
            .enabled(!this.syncing)
            .onClick(() => {
              this.toggleFavorite();
            })
            Button() {
              Row({ space: 4 }) {
                Icon({ name: ICON_DOWNLOAD, iconSize: 14, color: Theme.textPrimary })
                Text(this.downloading ? I18n.t('detail_queuing', '入队中…') : I18n.t('detail_download', '下载'))
                  .fontSize(13)
                  .fontColor(Theme.textPrimary)
              }
            }
            .height(40)
            .padding({ left: 6, right: 6 })
            .layoutWeight(1)
            .backgroundColor(Theme.glassStrong)
            .enabled(!this.downloading)
            .onClick(() => {
              this.downloadAll();
            })
          }
          .width('100%')

          Button(I18n.t('detail_bookmark_editor', '收藏设置（公开 / 私密 · 标签）'))
            .fontSize(12)
            .width('100%')
            .backgroundColor(Theme.glass)
            .fontColor(Theme.textSecondary)
            .onClick(() => {
              this.openBookmarkEditor();
            })

          if (this.illust.isUgoira) {
            Text(I18n.t('detail_ugoira_note', '动图为多帧：当前 HarmonyOS 版本以封面/首帧展示，逐帧播放排在后续阶段（见迁移记录）。'))
              .fontSize(11)
              .fontColor(Theme.textMuted)
              .width('100%')
          }
          if (this.illust.isManga) {
            Text(I18n.t('detail_manga_note', '漫画可在「看图 / 多图」中左右翻页阅读，支持双指缩放。'))
              .fontSize(11)
              .fontColor(Theme.textMuted)
              .width('100%')
          }
          if (this.illust.comment.length > 0) {
            Text(this.illust.comment.replace(new RegExp('</?[^>]+>', 'g'), ''))
              .fontSize(12)
              .fontColor(Theme.textSecondary)
              .width('100%')
          }

          if (this.related.length > 0) {
            Text(I18n.t('detail_related', '相关推荐'))
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(Theme.textPrimary)
              .width('100%')
              .margin({ top: 6 })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.related, (item: Illust) => {
                Column() {
                  Text(item.title)
                    .fontSize(12)
                    .fontColor(Theme.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  Text(item.userName)
                    .fontSize(10)
                    .fontColor(Theme.textSecondary)
                    .width('100%')
                }
                .padding(10)
                .width('48%')
                .margin({ right: '2%', bottom: 8 })
                .borderRadius(Radius.medium)
                .border({ width: Theme.mediaBorderWidth, color: Theme.mediaBorder })
                .backgroundColor(Theme.glass)
                .alignItems(HorizontalAlign.Start)
                .onClick(() => {
                  this.onOpen(new Route('detail', item));
                })
              }, (item: Illust) => '' + item.id)
            }
            .width('100%')
          }
        }
        .padding({ left: 16, right: 16, top: 8, bottom: 72 + Math.max(this.bottomIndicatorHeight, 16) })
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bgTop)

    if (this.beOpen) {
      this.bookmarkEditor()
    }
    }
    .width('100%')
    .height('100%')
  }
}
