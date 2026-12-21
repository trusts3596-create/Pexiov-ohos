import { promptAction } from '@kit.ArkUI';
import { Radius } from '../common/Radius';
import { AppState } from '../common/AppState';
import { Illust } from '../common/Types';
import { Route, ROUTE_DOWNLOADS, ROUTE_HIDDEN, ROUTE_LOGIN, ROUTE_SETTINGS } from '../common/Router';
import { AuthService } from '../services/AuthService';
import { GlassBackground, Theme } from '../components/Glass';
import { Icon, ICON_DOWNLOAD, ICON_FORWARD, ICON_HIDE, ICON_PROFILE, ICON_SETTINGS } from '../components/Icon';
import { HiddenMediaStore } from 'hidden_media';

@Component
export struct ProfilePage {
  onOpen: (route: Route) => void = () => {
  };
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

  private confirmLogout(): void {
    AlertDialog.show({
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
          promptAction.showToast({ message: '已退出登录' });
        },
      },
    });
  }

  @Builder
  entry(icon: string, title: string, subtitle: string, onTap: () => void) {
    Row() {
      Column() {
        Icon({ name: icon, iconSize: 18, color: Theme.textSecondary })
      }
      .width(28)
      Column({ space: 2 }) {
        Text(title).fontSize(15).fontColor(Theme.textPrimary)
        if (subtitle.length > 0) {
          Text(subtitle).fontSize(11).fontColor(Theme.textMuted)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Icon({ name: ICON_FORWARD, iconSize: 18, color: Theme.textMuted })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .borderRadius(Radius.medium)
    .backgroundColor(Theme.glass)
    .border({ width: 1, color: Theme.glassBorder })
    .onClick(() => {
      onTap();
    })
  }

  build() {
    Stack() {
      GlassBackground()
      Column() {
        Text('我的')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.textPrimary)
          .width('100%')
          .padding({ left: 16, right: 16, top: 14, bottom: 8 })

        Scroll() {
          Column({ space: 10 }) {
            // Account card
            Column({ space: 8 }) {
              Row({ space: 12 }) {
                Column() {
                  if (this.loggedIn) {
                    Icon({ name: ICON_PROFILE, iconSize: 24, color: Theme.textPrimary })
                  } else {
                    Text('?')
                      .fontSize(20)
                      .fontColor(Theme.textPrimary)
                  }
                }
                .width(48)
                .height(48)
                .borderRadius(Radius.circle)
                .backgroundColor(Theme.glassStrong)
                .justifyContent(FlexAlign.Center)

                Column({ space: 2 }) {
                  Text(this.loggedIn ? (this.userName.length > 0 ? this.userName : '已登录') : '未登录')
                    .fontSize(16)
                    .fontColor(Theme.textPrimary)
                  Text(this.loggedIn ? 'UID ' + this.userId + (this.premium ? ' · 会员' : '') : '登录后可推荐、关注、收藏同步')
                    .fontSize(12)
                    .fontColor(Theme.textSecondary)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (this.loggedIn) {
                  Button('退出')
                    .fontSize(12)
                    .height(30)
                    .backgroundColor(Theme.glassStrong)
                    .fontColor(Theme.textSecondary)
                    .onClick(() => this.confirmLogout())
                } else {
                  Button('登录')
                    .fontSize(13)
                    .height(32)
                    .backgroundColor(Theme.accentStrong)
                    .onClick(() => {
                      this.onOpen(new Route(ROUTE_LOGIN));
                    })
                }
              }
              .width('100%')

              Row({ space: 20 }) {
                Text('本地星标 ' + this.favoriteCount).fontSize(12).fontColor(Theme.textSecondary)
                Text('浏览历史 ' + AppState.get().history.length).fontSize(12).fontColor(Theme.textSecondary)
                Text('版本 ' + this.version).fontSize(12).fontColor(Theme.textSecondary)
              }
              .width('100%')
            }
            .padding(14)
            .borderRadius(Radius.medium)
            .backgroundColor(Theme.glass)
            .border({ width: 1, color: Theme.glassBorder })

            // Entries
            this.entry(ICON_DOWNLOAD, '下载队列', '批量保存原图、暂停与重试', () => {
              this.onOpen(new Route(ROUTE_DOWNLOADS));
            })
            this.entry(ICON_SETTINGS, '设置', '内容过滤、外观、下载、AI 翻译', () => {
              this.onOpen(new Route(ROUTE_SETTINGS));
            })
            if (this.hiddenUnlocked) {
              this.entry(ICON_HIDE, '隐藏媒体', this.hiddenEnabled ? '已启用 · 独立媒体库与播放器' : '已解锁但未启用', () => {
                this.onOpen(new Route(ROUTE_HIDDEN));
              })
            }

            // History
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
                  .onClick(() => {
                    AlertDialog.show({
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
                  })
              }
            }
            .width('100%')
            .margin({ top: 6 })

            if (this.history.length === 0) {
              Text('暂无浏览历史')
                .fontSize(12)
                .fontColor(Theme.textMuted)
                .width('100%')
                .padding({ top: 6, bottom: 6 })
            } else {
              ForEach(this.history, (item: Illust) => {
                Row({ space: 8 }) {
                  Text('•').fontSize(14).fontColor(Theme.accent)
                  Text(item.title)
                    .fontSize(13)
                    .fontColor(Theme.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  Text(item.userName)
                    .fontSize(11)
                    .fontColor(Theme.textSecondary)
                }
                .width('100%')
                .padding({ left: 12, right: 12, top: 9, bottom: 9 })
                .borderRadius(Radius.medium)
                .backgroundColor(Theme.glass)
                .onClick(() => {
                  this.onOpen(new Route('detail', item));
                })
              }, (item: Illust) => '' + item.id)
            }
          }
          .padding({ left: 16, right: 16, bottom: 20 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .onAppear(() => {
      this.reload();
    })
  }
}
