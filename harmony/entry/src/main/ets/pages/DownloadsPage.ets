import { promptAction } from '@kit.ArkUI';
import { Radius } from '../common/Radius';
import { DownloadManager, DownloadPageRow, DownloadStateView } from '../services/DownloadManager';
import { Theme } from '../components/Glass';
import { BackAction } from '../components/Icon';

/** 下载队列：暂停/继续、单项或批量重试、清理已完成记录（保留沙箱与相册文件）。 */
@Component
export struct DownloadsPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  onBack: () => void = () => {
  };
  @State view: DownloadStateView = { version: 1, paused: false, pages: [], waiting: 0, savedCount: 0, failedCount: 0 };
  private timer: number = -1;

  aboutToAppear(): void {
    this.refresh();
    this.timer = setInterval(() => {
      this.refresh();
    }, 1200);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private refresh(): void {
    this.view = DownloadManager.view();
  }

  private statusText(row: DownloadPageRow): string {
    if (row.saved) {
      return row.failure !== null && row.failure !== undefined && row.failure.length > 0 ? '已保存（' + row.failure + '）' : '已完成';
    }
    if (row.failure !== null && row.failure !== undefined && row.failure.length > 0) {
      return '失败：' + row.failure;
    }
    return '等待下载';
  }

  build() {
    Column() {
      Row() {
        BackAction({
          onTap: () => {
            this.onBack();
          },
        })
        Text('下载队列')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.textPrimary)
          .margin({ left: 8 })
        Blank()
        Text(this.view.paused ? '继续' : '暂停')
          .fontSize(13)
          .fontColor(Theme.accent)
          .onClick(async () => {
            await DownloadManager.setPaused(!this.view.paused);
            this.refresh();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 6 })

      Text('等待 ' + this.view.waiting + ' · 完成 ' + this.view.savedCount + ' · 失败 ' + this.view.failedCount)
        .fontSize(12)
        .fontColor(Theme.textSecondary)
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 6 })

      Row({ space: 8 }) {
        Button('重试全部失败')
          .fontSize(12)
          .height(32)
          .backgroundColor(Theme.glassStrong)
          .fontColor(Theme.textPrimary)
          .onClick(async () => {
            await DownloadManager.retryAll();
            this.refresh();
            promptAction.showToast({ message: '已重试全部失败任务' });
          })
        Button('清理已完成记录')
          .fontSize(12)
          .height(32)
          .backgroundColor(Theme.glass)
          .fontColor(Theme.textPrimary)
          .onClick(async () => {
            await DownloadManager.clearCompleted();
            this.refresh();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 8 })

      if (this.view.pages.length === 0) {
        Column({ space: 8 }) {
          Text('队列为空')
            .fontSize(14)
            .fontColor(Theme.textSecondary)
          Text('在作品详情或看图页点「下载」即可加入队列。文件保存在应用沙箱 Downloads/Pexiov 并尝试写入系统相册。')
            .fontSize(12)
            .fontColor(Theme.textMuted)
            .textAlign(TextAlign.Center)
        }
        .padding(24)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 8 }) {
          ForEach(this.view.pages, (row: DownloadPageRow) => {
            ListItem() {
              Column({ space: 4 }) {
                Row() {
                  Text(row.base)
                    .fontSize(13)
                    .fontColor(Theme.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  if (row.failure !== null && row.failure !== undefined && row.failure.length > 0 && !row.saved) {
                    Text('重试')
                      .fontSize(12)
                      .fontColor(Theme.accent)
                      .padding({ left: 8 })
                      .onClick(async () => {
                        await DownloadManager.retry(row.key);
                        this.refresh();
                      })
                  }
                }
                .width('100%')

                Text(this.statusText(row))
                  .fontSize(11)
                  .fontColor(row.saved ? Theme.success : ((row.failure !== null && row.failure !== undefined && row.failure.length > 0) ? Theme.danger : Theme.textMuted))
                  .width('100%')
              }
              .padding(12)
              .borderRadius(Radius.medium)
              .backgroundColor(Theme.glass)
              .border({ width: 1, color: Theme.glassBorder })
            }
          }, (row: DownloadPageRow) => row.key + '_' + (row.saved ? 's' : (row.failure !== null && row.failure !== undefined ? 'f' + row.failure : 'w')))
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 12 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentEndOffset(this.bottomIndicatorHeight + 24)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bgTop)
  }
}
