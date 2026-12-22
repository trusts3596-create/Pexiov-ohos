import { AppState } from '../common/AppState';
import { Illust } from '../common/Types';
import { Route } from '../common/Router';
import { GlassBackground, gridMargin, Theme } from '../components/Glass';
import { Radius } from '../common/Radius';
import { safeAlert } from '../common/Toast';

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

  build() {
    Stack() {
      GlassBackground()
      Column() {
        Row() {
          Text('浏览历史（共 ' + this.items.length + ' 条）')
            .fontSize(13)
            .fontColor(Theme.textMuted)
          Blank()
          if (this.items.length > 0) {
            Text('清空')
              .fontSize(13)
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
          Text('暂无浏览历史')
            .fontSize(13)
            .fontColor(Theme.textMuted)
            .width('100%')
            .padding({ left: gridMargin() + 8, right: gridMargin() + 8, top: 16, bottom: 16 })
            .margin({ left: gridMargin(), right: gridMargin() })
            .borderRadius(Radius.group)
            .backgroundColor(Theme.bgCard)
        } else {
          List() {
            ListItemGroup() {
              ForEach(this.items, (item: Illust) => {
                ListItem() {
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
