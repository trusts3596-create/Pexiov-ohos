import { AppState } from '../common/AppState';
import { Illust } from '../common/Types';
import { Route } from '../common/Router';
import { heroIdFor } from '../common/Hero';
import { Haptics } from '../common/Haptics';
import { PixivService } from '../services/PixivService';
import { AuthService } from '../services/AuthService';
import { GRID_MAX_WIDTH, GlassBackground, GlassHeader, gridMargin, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';
import { I18n } from '../common/I18n';

/**
 * 星标页：本地星标与 pixiv 账号收藏相互独立（与上游一致：轻点星标先存本地，已登录时另行同步）。
 */
@Component
export struct FavoritesPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('windowWidthVp') @Watch('onWindowWidthChanged') windowWidthVp: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  /** true 表示作为「我的 → 星标」独立 NavDestination 页渲染（无底部 Dock 避让、标题由系统栏提供）。 */
  @Prop asRoute: boolean = false;
  @State favorites: Illust[] = [];
  @State syncing: boolean = false;
  @State loggedIn: boolean = false;
  @State headerH: number = 78;
  @Prop @Watch('onActiveTick') activeTick: number = 0;

  /** 断点切换后重置顶栏实测高度，等待新宽度下 GlassHeader 重新测量，清除横屏残留留白。 */
  onWindowWidthChanged(): void {
    this.headerH = 78;
  }

  @Builder
  headerBar() {
    Column() {
      Row() {
        if (!this.asRoute) {
          Text(I18n.t('favorites_title', '星标'))
            .fontSize($r('sys.float.ohos_id_text_size_headline7'))
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.textPrimary)
        } else {
          Text(this.favorites.length > 0 ? I18n.tf('favorites_summary_count', '共 %d 条 · 长按卡片可移除', this.favorites.length) : I18n.tf('favorites_summary_count_only', '共 %d 条', this.favorites.length))
            .fontSize($r('sys.float.ohos_id_text_size_body3'))
            .fontColor(Theme.textSecondary)
        }
        Blank()
        if (this.loggedIn) {
          Text(this.syncing ? I18n.t('favorites_syncing', '同步中…') : I18n.t('favorites_sync_public', '同步公开收藏'))
            .fontSize($r('sys.float.ohos_id_text_size_body3'))
            .fontColor(Theme.accent)
            .padding({ left: 12, top: 4, bottom: 4 })
            .onClick(() => {
              if (!this.syncing) {
                this.syncPublicBookmarks();
              }
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: gridMargin(), right: gridMargin(), top: this.asRoute ? 8 : 14, bottom: this.asRoute ? 6 : 4 })

      if (!this.asRoute) {
        Text(I18n.tf('favorites_summary', '本地星标（长按卡片可移除）· 共 %d 条', this.favorites.length))
          .fontSize($r('sys.float.ohos_id_text_size_body3'))
          .fontColor(Theme.textMuted)
          .width('100%')
          .padding({ left: gridMargin(), right: gridMargin(), bottom: 8 })
      }
    }
    .width('100%')
  }

  aboutToAppear(): void {
    this.reload();
  }

  onActiveTick(): void {
    if (this.activeTick > 0) {
      this.reload();
    }
  }

  private reload(): void {
    this.favorites = AppState.get().favorites.slice();
    this.loggedIn = AuthService.loggedIn;
  }

  private async syncPublicBookmarks(): Promise<void> {
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      safeToast(this.getUIContext(), I18n.t('error_need_login', '请先登录'));
      return;
    }
    this.syncing = true;
    try {
      const list = await PixivService.bookmarks(AuthService.userId, token);
      if (list.length === 0) {
        safeToast(this.getUIContext(), I18n.t('favorites_sync_empty', '未拉取到公开收藏'));
      } else {
        const added = await AppState.get().mergeFavorites(list);
        safeToast(this.getUIContext(), I18n.tf('favorites_sync_done', '已同步 %d 条公开收藏，新增 %d 条', list.length, added));
        this.reload();
      }
    } finally {
      this.syncing = false;
    }
  }

  private confirmRemove(illust: Illust): void {
    safeAlert(this.getUIContext(), {
      title: I18n.t('favorites_remove_title', '移除本地星标'),
      message: I18n.t('favorites_remove_message', '仅移除本地星标，不会取消 pixiv 账号收藏。'),
      primaryButton: {
        value: I18n.t('common_cancel', '取消'),
        action: () => {
        },
      },
      secondaryButton: {
        value: I18n.t('favorites_remove_confirm', '移除'),
        fontColor: Theme.danger,
        action: async () => {
          Haptics.light();
          await AppState.get().removeFavorite(illust.id);
          this.reload();
        },
      },
    });
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      GlassBackground()
      Column() {
        if (this.asRoute) {
          // 独立 NavDestination 页：标题/返回由系统导航栏提供，此处只保留「同步公开收藏」与计数注记（原生文档流）。
          this.headerBar()
        }
        if (this.favorites.length === 0) {
          StatusHint({ text: I18n.t('favorites_empty', '还没有星标作品。\n在作品详情点「收藏」即可加入本地星标。'), loading: false })
        } else {
          Scroll() {
            Column() {
              IllustGrid({
                items: this.favorites,
                columns: AppState.get().columns,
                heroTab: 'favorites',
                onTap: (illust: Illust) => {
                  this.onOpen(new Route('detail', illust, undefined, undefined, undefined, heroIdFor('favorites', illust.id)));
                },
                onLongPress: (illust: Illust) => {
                  this.confirmRemove(illust);
                },
              })
            }
            .padding({
              left: gridMargin(),
              right: gridMargin(),
              top: this.asRoute ? 6 : this.headerH + 10,
              bottom: this.asRoute ? Math.max(this.bottomIndicatorHeight, 16) + 24 : dockContentInset(this.bottomIndicatorHeight),
            })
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
      if (!this.asRoute) {
        GlassHeader({
          onHeight: (h: number) => {
            this.headerH = h;
          },
        }) {
          this.headerBar()
        }
      }
    }
    .width('100%')
    .height('100%')
    .onAppear(() => {
      this.reload();
    })
  }
}
