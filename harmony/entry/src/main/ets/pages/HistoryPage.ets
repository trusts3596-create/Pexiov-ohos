import { AppState } from '../common/AppState';
import { Illust } from '../common/Types';
import { Route } from '../common/Router';
import { GlassBackground, gridMargin, Theme } from '../components/Glass';
import { Icon, ICON_FORWARD } from '../components/Icon';
import { Radius } from '../common/Radius';
import { safeAlert } from '../common/Toast';
import { I18n } from '../common/I18n';

/** 浏览历史独立页：复用 AppState.history 数据源，支持单条直达详情与清空。 */
@Component
export struct HistoryPage {
  onOpen: (route: Route) => void = () => {
  };
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @State items: Illust[] = [];

  aboutToAppear(): void {
    this.reload();
  }

  private reload(): void {
    this.items = AppState.get().history.slice();
  }

  private confirmClear(): void {
    safeAlert(this.getUIContext(), {
      title: I18n.t('history_clear_title', '清空历史'),
      message: I18n.t('history_clear_message', '清空浏览历史与小说阅读进度（不影响本地星标）。'),
      primaryButton: {
        value: I18n.t('common_cancel', '取消'),
        action: () => {
        },
      },
      secondaryButton: {
        value: I18n.t('common_clear', '清空'),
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

  build() {
    Stack() {
      GlassBackground()
      Column() {
        Row() {
          Text(I18n.tf('history_summary', '浏览历史（共 %d 条）', this.items.length))
            .fontSize($r('sys.float.ohos_id_text_size_body3'))
            .fontColor(Theme.textMuted)
          Blank()
          if (this.items.length > 0) {
            Text(I18n.t('common_clear', '清空'))
              .fontSize($r('sys.float.ohos_id_text_size_body2'))
              .fontColor(Theme.danger)
              .padding({ left: 10, right: 4, top: 6, bottom: 6 })
              .onClick(() => {
                this.confirmClear();
              })
          }
        }
        .width('100%')
        .padding({ left: gridMargin(), right: gridMargin(), top: 10, bottom: 8 })

        if (this.items.length === 0) {
          Column() {
            Column({ space: 4 }) {
              Text(I18n.t('history_empty', '暂无浏览历史'))
                .fontSize($r('sys.float.ohos_id_text_size_body1'))
                .fontColor(Theme.textPrimary)
              Text(I18n.t('history_empty_hint', '浏览过的作品会出现在这里，点击可直接回到详情。'))
                .fontSize($r('sys.float.ohos_id_text_size_body3'))
                .fontColor(Theme.textMuted)
                .textAlign(TextAlign.Center)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 28, bottom: 28 })
            .borderRadius(Radius.group)
            .backgroundColor(Theme.bgCard)
          }
          .width('100%')
          .padding({ left: gridMargin(), right: gridMargin() })
        } else {
          List() {
            ListItemGroup() {
              ForEach(this.items, (item: Illust) => {
                ListItem() {
                  Row({ space: 10 }) {
                    Text(item.title.length > 0 ? item.title : I18n.t('history_untitled', '未命名作品'))
                      .fontSize($r('sys.float.ohos_id_text_size_body1'))
                      .fontWeight(FontWeight.Medium)
                      .fontColor(Theme.textPrimary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                    Text(item.userName)
                      .fontSize($r('sys.float.ohos_id_text_size_body3'))
                      .fontColor(Theme.textMuted)
                      .maxLines(1)
                    Icon({ name: ICON_FORWARD, iconSize: 16, color: Theme.textMuted })
                  }
                  .width('100%')
                  .padding({ left: 16, right: 12, top: 13, bottom: 13 })
                  // 官方 List 触控反馈：按压态铺语义底色（stateStyles），整行热区由本 Row 接收。
                  .stateStyles({
                    normal: {
                      .backgroundColor(Color.Transparent)
                    },
                    pressed: {
                      .backgroundColor(Theme.bgElevated)
                    },
                  })
                  .hitTestBehavior(HitTestMode.Block)
                  .onClick(() => {
                    this.onOpen(new Route('detail', item));
                  })
                }
              }, (item: Illust) => '' + item.id)
            }
            .width('100%')
            .borderRadius(Radius.group)
            .backgroundColor(Theme.bgCard)
            .clip(true)
            .divider(this.groupDivider())
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: gridMargin(), right: gridMargin() })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .contentEndOffset(Math.max(this.bottomIndicatorHeight, 16) + 16)
        }
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bgTop)
    .onAppear(() => {
      this.reload();
    })
  }
}
