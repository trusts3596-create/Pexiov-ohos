import { AppState } from '../common/AppState';
import { Illust } from '../common/Types';
import { Route, ROUTE_DOWNLOADS, ROUTE_FAVORITES, ROUTE_HIDDEN, ROUTE_LOGIN, ROUTE_SETTINGS } from '../common/Router';
import { AuthService } from '../services/AuthService';
import { GlassBackground, Theme } from '../components/Glass';
import { Icon, ICON_DOWNLOAD, ICON_FAVORITES_FILL, ICON_FORWARD, ICON_HIDE, ICON_PROFILE, ICON_SETTINGS } from '../components/Icon';
import { Radius } from '../common/Radius';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { HiddenMediaStore } from 'hidden_media';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';

interface ProfileEntry {
  icon: string;
  title: string;
  subtitle: string;
  action: string;
  badge: string;
}

/**
 * 「我的」页 — HarmonyOS Grouped List：大资料卡（24vp）、下载/设置同组（20vp + 0.5vp 分割线）、
 * 浏览历史整组平铺（仅组首尾 20vp 圆角，无逐条胶囊背景与描边）。
 */
@Component
export struct ProfilePage {
  onOpen: (route: Route) => void = () => {
  };
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('showMineFavorites') showMineFavorites: number = 1;
  @State loggedIn: boolean = false;
  @State userName: string = '';
  @State userId: number = 0;
  @State premium: boolean = false;
  @State favoriteCount: number = 0;
  @State history: Illust[] = [];
  @State hiddenUnlocked: boolean = false;
  @State hiddenEnabled: boolean = false;
  @State version: string = '1.6.119';
  @Prop @Watch('onActiveTick') activeTick: number = 0;

  aboutToAppear(): void {
    this.reload();
  }

  onActiveTick(): void {
    if (this.activeTick > 0) {
      this.reload();
    }
  }

  private reload(): void {
    this.loggedIn = AuthService.loggedIn;
    this.userName = AuthService.userName;
    this.userId = AuthService.userId;
    this.premium = AuthService.premiumKnown && AuthService.isPremium;
    this.favoriteCount = AppState.get().favorites.length;
    this.history = AppState.get().history.slice(0, 20);
    this.hiddenUnlocked = HiddenMediaStore.get().isUnlocked();
    this.hiddenEnabled = HiddenMediaStore.get().isEnabled();
  }

  private entries(): ProfileEntry[] {
    const list: ProfileEntry[] = [];
    if (this.showMineFavorites !== 0) {
      const fav: ProfileEntry = {
        icon: ICON_FAVORITES_FILL,
        title: '星标',
        subtitle: '本地星标作品 · 长按卡片可移除',
        action: ROUTE_FAVORITES,
        badge: '' + this.favoriteCount,
      };
      list.push(fav);
    }
    const download: ProfileEntry = { icon: ICON_DOWNLOAD, title: '下载队列', subtitle: '批量保存原图、暂停与重试', action: ROUTE_DOWNLOADS, badge: '' };
    const settings: ProfileEntry = { icon: ICON_SETTINGS, title: '设置', subtitle: '内容过滤、外观、下载、AI 翻译', action: ROUTE_SETTINGS, badge: '' };
    list.push(download);
    list.push(settings);
    if (this.hiddenUnlocked) {
      const hidden: ProfileEntry = {
        icon: ICON_HIDE,
        title: '隐藏媒体',
        subtitle: this.hiddenEnabled ? '已启用 · 独立媒体库与播放器' : '已解锁但未启用',
        action: ROUTE_HIDDEN,
        badge: '',
      };
      list.push(hidden);
    }
    return list;
  }

  private openEntry(action: string): void {
    if (action === ROUTE_FAVORITES) {
      this.onOpen(new Route(ROUTE_FAVORITES));
    } else if (action === ROUTE_DOWNLOADS) {
      this.onOpen(new Route(ROUTE_DOWNLOADS));
    } else if (action === ROUTE_SETTINGS) {
      this.onOpen(new Route(ROUTE_SETTINGS));
    } else if (action === ROUTE_HIDDEN) {
      this.onOpen(new Route(ROUTE_HIDDEN));
    }
  }

  private confirmLogout(): void {
    safeAlert(this.getUIContext(), {
      title: '退出登录',
      message: '将清除本机保存的 pixiv 令牌（本地星标与历史保留）。',
      primaryButton: {
        value: '取消',
        action: () => {
        },
      },
      secondaryButton: {
        value: '退出',
        fontColor: Theme.danger,
        action: async () => {
          await AuthService.logout();
          this.reload();
          safeToast(this.getUIContext(), '已退出登录');
        },
      },
    });
  }

  private confirmClearHistory(): void {
    safeAlert(this.getUIContext(), {
      title: '清空历史',
      message: '清空浏览历史与小说阅读进度（不影响本地星标）。',
      primaryButton: {
        value: '取消',
        action: () => {
        },
      },
      secondaryButton: {
        value: '清空',
        fontColor: Theme.danger,
        action: async () => {
          await AppState.get().clearHistory();
          this.reload();
        },
      },
    });
  }

  private groupDivider(): ListDividerOptions {
    const opt: ListDividerOptions = { strokeWidth: 0.5, color: Theme.divider, startMargin: 16, endMargin: 0 };
    return opt;
  }

  @Builder
  entryRow(item: ProfileEntry) {
    Row({ space: 12 }) {
      Icon({ name: item.icon, iconSize: 20, color: Theme.textSecondary })
      Column({ space: 2 }) {
        Text(item.title).fontSize(15).fontColor(Theme.textPrimary)
        if (item.subtitle.length > 0) {
          Text(item.subtitle).fontSize(12).fontColor(Theme.textMuted)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (item.badge.length > 0) {
        Text(item.badge)
          .fontSize(12)
          .fontColor(Theme.textContrary)
          .backgroundColor(Theme.accent2)
          .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          .borderRadius(Radius.capsule)
      }
      Icon({ name: ICON_FORWARD, iconSize: 16, color: Theme.textMuted })
    }
    .width('100%')
    .padding({ left: 16, right: 14, top: 13, bottom: 13 })
    // 整行热区（图标/标题/副标题/箭头）统一由本 Row 接收点击，不被子节点或滚动容器吞掉。
    .hitTestBehavior(HitTestMode.Block)
    .onClick(() => {
      this.openEntry(item.action);
    })
  }

  @Builder
  historyRow(item: Illust) {
    Row({ space: 10 }) {
      Text(item.title.length > 0 ? item.title : '未命名作品')
        .fontSize(14)
        .fontColor(Theme.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
      Text(item.userName)
        .fontSize(12)
        .fontColor(Theme.textMuted)
        .maxLines(1)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 13, bottom: 13 })
    .onClick(() => {
      this.onOpen(new Route('detail', item));
    })
  }

  build() {
    Stack() {
      GlassBackground()
      Column() {
        Text('我的')
          .fontSize(30)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.textPrimary)
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 8 })

        List() {
          // ---- Large user profile card (24vp) ----
          ListItem() {
            Column({ space: 12 }) {
              Row({ space: 12 }) {
                Column() {
                  if (this.loggedIn) {
                    Icon({ name: ICON_PROFILE, iconSize: 24, color: Theme.textPrimary })
                  } else {
                    Text('?').fontSize(20).fontColor(Theme.textPrimary)
                  }
                }
                .width(48)
                .height(48)
                .borderRadius(Radius.circle)
                .backgroundColor(Theme.bgElevated)
                .justifyContent(FlexAlign.Center)

                Column({ space: 2 }) {
                  Text(this.loggedIn ? (this.userName.length > 0 ? this.userName : '已登录') : '未登录')
                    .fontSize(17)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Theme.textPrimary)
                  Text(this.loggedIn ? 'UID ' + this.userId + (this.premium ? ' · 会员' : '') : '登录后可推荐、关注、收藏同步')
                    .fontSize(12)
                    .fontColor(Theme.textSecondary)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (this.loggedIn) {
                  Button('退出', { type: ButtonType.Capsule })
                    .fontSize(12)
                    .height(32)
                    .padding({ left: 14, right: 14 })
                    .backgroundColor(Theme.bgElevated)
                    .fontColor(Theme.textSecondary)
                    .onClick(() => this.confirmLogout())
                } else {
                  Button('登录', { type: ButtonType.Capsule })
                    .fontSize(13)
                    .height(32)
                    .padding({ left: 16, right: 16 })
                    .backgroundColor(Theme.accent)
                    .fontColor(Theme.textContrary)
                    .onClick(() => {
                      this.onOpen(new Route(ROUTE_LOGIN));
                    })
                }
              }
              .width('100%')

              Row({ space: 18 }) {
                Text('本地星标 ' + this.favoriteCount).fontSize(12).fontColor(Theme.textSecondary)
                Text('浏览历史 ' + AppState.get().history.length).fontSize(12).fontColor(Theme.textSecondary)
                Text('版本 ' + this.version).fontSize(12).fontColor(Theme.textSecondary)
              }
              .width('100%')
            }
            .padding(16)
            .width('100%')
            .borderRadius(Radius.large)
            .backgroundColor(Theme.bgCard)
          }

          // ---- 下载队列 + 设置 in ONE ListItemGroup (20vp shell, hairline dividers) ----
          ListItemGroup() {
            ForEach(this.entries(), (item: ProfileEntry) => {
              ListItem() {
                this.entryRow(item)
              }
            }, (item: ProfileEntry) => item.action)
          }
          .width('100%')
          .margin({ top: 12 })
          .borderRadius(Radius.group)
          .backgroundColor(Theme.bgCard)
          .clip(true)
          .divider(this.groupDivider())

          // ---- 浏览历史 header + one flat ListItemGroup ----
          ListItem() {
            Row() {
              Text('浏览历史')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(Theme.textPrimary)
              Blank()
              if (this.history.length > 0) {
                Text('清空')
                  .fontSize(12)
                  .fontColor(Theme.danger)
                  .padding({ left: 10, top: 4, bottom: 4 })
                  .onClick(() => {
                    this.confirmClearHistory();
                  })
              }
            }
            .width('100%')
            .padding({ left: 4, right: 4, top: 16, bottom: 8 })
          }

          if (this.history.length === 0) {
            ListItem() {
              Text('暂无浏览历史')
                .fontSize(13)
                .fontColor(Theme.textMuted)
                .width('100%')
                .padding({ left: 16, right: 16, top: 16, bottom: 16 })
                .borderRadius(Radius.group)
                .backgroundColor(Theme.bgCard)
            }
          } else {
            ListItemGroup() {
              ForEach(this.history, (item: Illust) => {
                ListItem() {
                  this.historyRow(item)
                }
              }, (item: Illust) => '' + item.id)
            }
            .width('100%')
            .borderRadius(Radius.group)
            .backgroundColor(Theme.bgCard)
            .clip(true)
            .divider(this.groupDivider())
          }

          ListItem() {
            Column().width('100%').height(8)
          }
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentEndOffset(dockContentInset(this.bottomIndicatorHeight))
        .onDidScroll((scrollOffset: number, state: ScrollState) => {
          DockMotion.scroll(scrollOffset, state);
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
