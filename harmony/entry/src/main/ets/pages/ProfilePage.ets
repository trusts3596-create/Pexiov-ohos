import { AppState } from '../common/AppState';
import { Route, ROUTE_DOWNLOADS, ROUTE_FAVORITES, ROUTE_HIDDEN, ROUTE_HISTORY, ROUTE_LOGIN, ROUTE_SETTINGS } from '../common/Router';
import { AuthService } from '../services/AuthService';
import { Theme } from '../components/Glass';
import { I18n } from '../common/I18n';
import { Icon, ICON_DOWNLOAD, ICON_FAVORITES_FILL, ICON_FORWARD, ICON_HIDE, ICON_PROFILE, ICON_REFRESH, ICON_SETTINGS, ICON_THEME_DARK, ICON_THEME_LIGHT, ICON_THEME_SYSTEM } from '../components/Icon';
import { ThemeMode } from '../infra/theme/ThemeModeController';

import { Radius } from '../common/Radius';
import { DockMotion } from '../common/DockMotion';
import { dockContentInset } from '../components/Glass';
import { HiddenMediaStore } from 'hidden_media';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';
import { Haptics } from '../common/Haptics';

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
  @State historyCount: number = 0;
  @State hiddenUnlocked: boolean = false;
  @State hiddenEnabled: boolean = false;
  @State version: string = '1.6.119';
  @Prop @Watch('onActiveTick') activeTick: number = 0;
  @StorageProp('themeMode') themeMode: string = 'system';
  @State themeA11y: string = '';
  @State themeToast: string = '';

  aboutToAppear(): void {
    this.reload();
    this.syncThemeUi();
  }

  private syncThemeUi(): void {
    this.themeMode = AppState.get().theme;
    this.themeA11y = I18n.tf('theme_mode_a11y', '主题：%s', AppState.get().themeLabel());
    this.themeToast = I18n.tf('theme_mode_toast', '主题：%s', AppState.get().themeLabel());
  }

  /** 三态循环：跟随系统 → 浅色 → 深色 → 跟随系统（底层 ThemeModeController 持久化）。 */
  private async cycleThemeMode(): Promise<void> {
    Haptics.light();
    const next: ThemeMode = this.themeMode === 'system' ? 'light' : (this.themeMode === 'light' ? 'dark' : 'system');
    await AppState.get().setTheme(next);
    this.syncThemeUi();
    safeToast(this.getUIContext(), this.themeToast);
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
    this.historyCount = AppState.get().history.length;
    this.hiddenUnlocked = HiddenMediaStore.get().isUnlocked();
    this.hiddenEnabled = HiddenMediaStore.get().isEnabled();
  }

  /** 分组入口行：文案全走 I18n 词条（缺译文回退简体中文原文）。 */
  private entries(): ProfileEntry[] {
    const list: ProfileEntry[] = [];
    if (this.showMineFavorites !== 0) {
      const fav: ProfileEntry = {
        icon: ICON_FAVORITES_FILL,
        title: I18n.t('profile_entry_favorites', '星标'),
        subtitle: I18n.t('profile_entry_favorites_sub', '本地星标作品 · 长按卡片可移除'),
        action: ROUTE_FAVORITES,
        badge: '' + this.favoriteCount,
      };
      list.push(fav);
    }
    const download: ProfileEntry = {
      icon: ICON_DOWNLOAD,
      title: I18n.t('profile_entry_downloads', '下载队列'),
      subtitle: I18n.t('profile_entry_downloads_sub', '批量保存原图、暂停与重试'),
      action: ROUTE_DOWNLOADS,
      badge: '',
    };
    const settings: ProfileEntry = {
      icon: ICON_SETTINGS,
      title: I18n.t('profile_entry_settings', '设置'),
      subtitle: I18n.t('profile_entry_settings_sub', '内容过滤、显示、下载、AI 翻译'),
      action: ROUTE_SETTINGS,
      badge: '',
    };
    const history: ProfileEntry = {
      icon: ICON_REFRESH,
      title: I18n.t('profile_entry_history', '浏览历史'),
      subtitle: I18n.t('profile_entry_history_sub', '最近浏览的作品，点击查看详情'),
      action: ROUTE_HISTORY,
      badge: this.historyCount > 0 ? '' + this.historyCount : '',
    };
    list.push(download);
    list.push(settings);
    list.push(history);
    if (this.hiddenUnlocked) {
      const hidden: ProfileEntry = {
        icon: ICON_HIDE,
        title: I18n.t('profile_entry_hidden', '隐藏媒体'),
        subtitle: this.hiddenEnabled ? I18n.t('profile_entry_hidden_on', '已启用 · 独立媒体库') : I18n.t('profile_entry_hidden_off', '已解锁但未启用'),
        action: ROUTE_HIDDEN,
        badge: '',
      };
      list.push(hidden);
    }
    return list;
  }

  private openEntry(action: string): void {
    if (action === ROUTE_HISTORY) {
      this.onOpen(new Route(ROUTE_HISTORY));
    } else if (action === ROUTE_FAVORITES) {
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
      title: I18n.t('profile_logout_title', '退出登录'),
      message: I18n.t('profile_logout_message', '将清除本机保存的 pixiv 令牌（本地星标与历史保留）。'),
      primaryButton: {
        value: I18n.t('common_cancel', '取消'),
        action: () => {
        },
      },
      secondaryButton: {
        value: I18n.t('common_logout', '退出'),
        fontColor: Theme.danger,
        action: async () => {
          await AuthService.logout();
          this.reload();
          safeToast(this.getUIContext(), I18n.t('profile_logout_done', '已退出登录'));
        },
      },
    });
  }

  private groupDivider(): ListDividerOptions {
    const opt: ListDividerOptions = { strokeWidth: 0.5, color: Theme.divider, startMargin: 50, endMargin: 0 };
    return opt;
  }

  @Builder
  entryRow(item: ProfileEntry) {
    Row({ space: 12 }) {
      Icon({ name: item.icon, iconSize: 22, color: Theme.textSecondary })
      Column({ space: 3 }) {
        Text(item.title)
          .fontSize($r('sys.float.ohos_id_text_size_body1'))
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.textPrimary)
        if (item.subtitle.length > 0) {
          // 副标题用 secondary（浅色不再过淡）：与设置页副标题同一可读性口径。
          // 英文副标题更长：两行上限 + 省略号，避免把入口行撑高或挤压右侧角标。
          Text(item.subtitle).fontSize($r('sys.float.ohos_id_text_size_body3')).fontColor(Theme.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (item.badge.length > 0) {
        Text(item.badge)
          .fontSize($r('sys.float.ohos_id_text_size_caption'))
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.textContrary)
          .textAlign(TextAlign.Center)
          .constraintSize({ minWidth: 22 })
          .lineHeight(18)
          .padding({ left: 7, right: 7 })
          .backgroundColor(Theme.accent2)
          .borderRadius(Radius.capsule)
      }
      Icon({ name: ICON_FORWARD, iconSize: 16, color: Theme.textMuted })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 16, right: 12, top: 14, bottom: 14 })
    // 官方 List 触控反馈：按压态铺语义灰底（stateStyles），整行热区仍由本 Row 接收点击。
    .stateStyles({
      normal: {
        .backgroundColor(Color.Transparent)
      },
      pressed: {
        .backgroundColor(Theme.bgControl)
      },
    })
    // 整行热区（图标/标题/副标题/箭头）统一由本 Row 接收点击，不被子节点或滚动容器吞掉。
    .hitTestBehavior(HitTestMode.Block)
    .onClick(() => {
      this.openEntry(item.action);
    })
  }

  build() {
    Stack() {
      // 页底：sys.color.background_secondary（浅色灰白 / 深色黑），卡片才用更高的 comp_background_primary，
      // 解决浅色模式下页底与卡片同为纯白、无法区分「页面底色 vs 圆角卡片层级」的问题。
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Theme.bgPage)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      Column() {
        Row() {
          Text(I18n.t('profile_title', '我的'))
            .fontSize($r('sys.float.ohos_id_text_size_headline6'))
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.textPrimary)
            .layoutWeight(1)
          // 主题三态开关（唯一入口）：浅色 / 深色 / 跟随系统；紧凑图标控件，避让状态栏与挖孔。
          Row() {
            Icon({ name: this.themeMode === 'light' ? ICON_THEME_LIGHT : (this.themeMode === 'dark' ? ICON_THEME_DARK : ICON_THEME_SYSTEM), iconSize: 18, color: Theme.accent })
          }
          .width(40)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .borderRadius(Radius.capsule)
          .border({ width: 1, color: Theme.cardBorder })
          .backgroundColor(Theme.glass)
          .accessibilityText(this.themeA11y)
          .onClick(() => {
            this.cycleThemeMode();
          })
        }
        .width('100%')
        // 标题与下方 680vp 居中的列表同宽同左缘：窄屏铺满，宽窗口随列表一起收窄居中。
        .constraintSize({ maxWidth: 680 })
        .padding({ left: 16, right: 16, top: 12, bottom: 8 })

        List() {
          // ---- Large user profile card (24vp) ----
          ListItem() {
            Column({ space: 16 }) {
              Row({ space: 14 }) {
                Column() {
                  if (this.loggedIn) {
                    Icon({ name: ICON_PROFILE, iconSize: 26, color: Theme.textPrimary })
                  } else {
                    Text('?').fontSize(22).fontColor(Theme.textPrimary)
                  }
                }
                .width(56)
                .height(56)
                .borderRadius(Radius.circle)
                .backgroundColor(Theme.bgControl)
                .justifyContent(FlexAlign.Center)

                Column({ space: 3 }) {
                  Text(this.loggedIn ? (this.userName.length > 0 ? this.userName : I18n.t('profile_logged_in', '已登录')) : I18n.t('profile_not_logged_in', '未登录'))
                    .fontSize($r('sys.float.ohos_id_text_size_headline9'))
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Theme.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.loggedIn ? I18n.t('profile_uid', 'UID') + ' ' + this.userId + (this.premium ? ' · ' + I18n.t('profile_member', '会员') : '') : I18n.t('profile_login_hint', '登录后可推荐、关注、收藏同步'))
                    .fontSize($r('sys.float.ohos_id_text_size_body3'))
                    .fontColor(Theme.textSecondary)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (this.loggedIn) {
                  Button(I18n.t('common_logout', '退出'), { type: ButtonType.Capsule })
                    .fontSize($r('sys.float.ohos_id_text_size_button2'))
                    .height(32)
                    .padding({ left: 14, right: 14 })
                    .backgroundColor(Theme.bgControl)
                    .fontColor(Theme.textSecondary)
                    .onClick(() => this.confirmLogout())
                } else {
                  Button(I18n.t('common_login', '登录'), { type: ButtonType.Capsule })
                    .fontSize($r('sys.float.ohos_id_text_size_button2'))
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

              Row() {
                Row({ space: 4 }) {
                  Text(I18n.t('profile_local_favorites', '本地星标')).fontSize($r('sys.float.ohos_id_text_size_body3')).fontColor(Theme.textSecondary)
                  Text('' + this.favoriteCount).fontSize($r('sys.float.ohos_id_text_size_sub_title3')).fontWeight(FontWeight.Medium).fontColor(Theme.textPrimary)
                }
                Row({ space: 4 }) {
                  Text(I18n.t('profile_history', '浏览历史')).fontSize($r('sys.float.ohos_id_text_size_body3')).fontColor(Theme.textSecondary)
                  Text('' + this.historyCount).fontSize($r('sys.float.ohos_id_text_size_sub_title3')).fontWeight(FontWeight.Medium).fontColor(Theme.textPrimary)
                }
                .margin({ left: 18 })
                Row({ space: 4 }) {
                  Text(I18n.t('profile_version', '版本')).fontSize($r('sys.float.ohos_id_text_size_body3')).fontColor(Theme.textSecondary)
                  Text(this.version).fontSize($r('sys.float.ohos_id_text_size_sub_title3')).fontWeight(FontWeight.Medium).fontColor(Theme.textPrimary)
                }
                .margin({ left: 18 })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .padding({ left: 18, right: 18, top: 18, bottom: 16 })
            .borderRadius(Radius.large)
            .backgroundColor(Theme.bgSurface)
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
          .backgroundColor(Theme.bgSurface)
          .clip(true)
          .divider(this.groupDivider())

          ListItem() {
            Column().width('100%').height(8)
          }
        }
        .layoutWeight(1)
        .width('100%')
        // 横屏/宽屏：资料卡与功能列表最大宽度 680vp 居中，避免头像与「退出」被拉到两端。
        .constraintSize({ maxWidth: 680 })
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
      .alignItems(HorizontalAlign.Center)
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
