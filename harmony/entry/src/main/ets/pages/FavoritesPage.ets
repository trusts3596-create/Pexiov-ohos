import { AppState } from '../common/AppState';
import { Illust } from '../common/Types';
import { Route } from '../common/Router';
import { heroIdFor } from '../common/Hero';
import { Haptics } from '../common/Haptics';
import { PixivService } from '../services/PixivService';
import { AuthService } from '../services/AuthService';
import { GRID_MAX_WIDTH, GlassBackground, gridColumns, gridMargin, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';

/**
 * 星标页：本地星标与 pixiv 账号收藏相互独立（与上游一致：轻点星标先存本地，已登录时另行同步）。
 */
@Component
export struct FavoritesPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('windowWidthVp') windowWidthVp: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  @State favorites: Illust[] = [];
  @State syncing: boolean = false;
  @State loggedIn: boolean = false;
  @State headerH: number = 78;
  @Prop @Watch('onActiveTick') activeTick: number = 0;

  /** 横屏/宽屏（≥600vp）：顶栏悬浮模糊，列表首屏加顶部留白。 */
  private wideHeader(): boolean {
    return this.windowWidthVp >= 600;
  }

  @Builder
  headerBar() {
    Column() {
      Row() {
        Text('星标')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.textPrimary)
        Blank()
        if (this.loggedIn) {
          Text(this.syncing ? '同步中…' : '同步公开收藏')
            .fontSize(13)
            .fontColor(Theme.accent)
            .onClick(() => {
              if (!this.syncing) {
                this.syncPublicBookmarks();
              }
            })
        }
      }
      .width('100%')
      .padding({ left: gridMargin(), right: gridMargin(), top: 14, bottom: 4 })

      Text('本地星标（长按卡片可移除）· 共 ' + this.favorites.length + ' 条')
        .fontSize(12)
        .fontColor(Theme.textMuted)
        .width('100%')
        .padding({ left: gridMargin(), right: gridMargin(), bottom: 8 })
    }
    .width('100%')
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
      safeToast(this.getUIContext(), '请先登录');
      return;
    }
    this.syncing = true;
    try {
      const list = await PixivService.bookmarks(AuthService.userId, token);
      if (list.length === 0) {
        safeToast(this.getUIContext(), '未拉取到公开收藏');
      } else {
        const added = await AppState.get().mergeFavorites(list);
        safeToast(this.getUIContext(), '已同步 ' + list.length + ' 条公开收藏，新增 ' + added + ' 条');
        this.reload();
      }
    } finally {
      this.syncing = false;
    }
  }

  private confirmRemove(illust: Illust): void {
    safeAlert(this.getUIContext(), {
      title: '移除本地星标',
      message: '仅移除本地星标，不会取消 pixiv 账号收藏。',
      primaryButton: {
        value: '取消',
        action: () => {
        },
      },
      secondaryButton: {
        value: '移除',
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
        if (!this.wideHeader()) {
          this.headerBar()
        }

        if (this.favorites.length === 0) {
          StatusHint({ text: '还没有星标作品。\n在作品详情点「收藏」即可加入本地星标。', loading: false })
        } else {
          Scroll() {
            Column() {
              IllustGrid({
                items: this.favorites,
                columns: gridColumns(AppState.get().columns),
                heroTab: 'favorites',
                onTap: (illust: Illust) => {
                  this.onOpen(new Route('detail', illust, undefined, undefined, undefined, heroIdFor('favorites', illust.id)));
                },
                onLongPress: (illust: Illust) => {
                  this.confirmRemove(illust);
                },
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
  .onAppear(() => {
      this.reload();
    })
  }
}
