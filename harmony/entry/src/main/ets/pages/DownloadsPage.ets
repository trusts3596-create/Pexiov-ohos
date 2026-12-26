import { Radius } from '../common/Radius';
import { DownloadManager, DownloadPageRow, DownloadStateView } from '../services/DownloadManager';
import { Theme } from '../components/Glass';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';
import { I18n } from '../common/I18n';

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
      return row.failure !== null && row.failure !== undefined && row.failure.length > 0 ? I18n.tf('downloads_saved_with_note', '已保存（%s）', row.failure) : I18n.t('downloads_done', '已完成');
    }
    if (row.failure !== null && row.failure !== undefined && row.failure.length > 0) {
      return I18n.tf('downloads_failed', '失败：%s', row.failure);
    }
    return I18n.t('downloads_waiting', '等待下载');
  }

  private groupDivider(): ListDividerOptions {
    const opt: ListDividerOptions = { strokeWidth: 0.5, color: Theme.divider, startMargin: 16, endMargin: 0 };
    return opt;
  }

  build() {
    Column() {
      Row() {
        Text(I18n.tf('downloads_summary', '等待 %d · 完成 %d · 失败 %d', this.view.waiting, this.view.savedCount, this.view.failedCount))
          .fontSize($r('sys.float.ohos_id_text_size_body3'))
          .fontColor(Theme.textSecondary)
        Blank()
        Text(this.view.paused ? I18n.t('downloads_resume', '继续') : I18n.t('downloads_pause', '暂停'))
          .fontSize($r('sys.float.ohos_id_text_size_body2'))
          .fontColor(Theme.accent)
          .padding({ left: 12, right: 2, top: 6, bottom: 6 })
          .onClick(async () => {
            await DownloadManager.setPaused(!this.view.paused);
            this.refresh();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 14, top: 10, bottom: 6 })

      Row({ space: 8 }) {
        Button(I18n.t('downloads_retry_all', '重试全部失败'))
          .fontSize($r('sys.float.ohos_id_text_size_button3'))
          .height(32)
          .backgroundColor(Theme.bgElevated)
          .fontColor(Theme.textPrimary)
          .onClick(async () => {
            await DownloadManager.retryAll();
            this.refresh();
            safeToast(this.getUIContext(), I18n.t('downloads_retry_all_done', '已重试全部失败任务'));
          })
        Button(I18n.t('downloads_clear_done', '清理已完成记录'))
          .fontSize($r('sys.float.ohos_id_text_size_button3'))
          .height(32)
          .backgroundColor(Theme.bgElevated)
          .fontColor(Theme.textPrimary)
          .onClick(async () => {
            await DownloadManager.clearCompleted();
            this.refresh();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 8 })

      if (this.view.pages.length === 0) {
        Column() {
          Column({ space: 4 }) {
            Text(I18n.t('downloads_empty', '队列为空'))
              .fontSize($r('sys.float.ohos_id_text_size_body1'))
              .fontColor(Theme.textPrimary)
            Text(I18n.t('downloads_empty_hint', '在作品详情或看图页点「下载」即可加入队列。文件保存在应用沙箱 Downloads/Pexiov 并尝试写入系统相册。'))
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
        .padding({ left: 16, right: 16 })
      } else {
        List() {
          ListItemGroup() {
            ForEach(this.view.pages, (row: DownloadPageRow) => {
              ListItem() {
                Column({ space: 4 }) {
                  Row() {
                    Text(row.base)
                      .fontSize($r('sys.float.ohos_id_text_size_body1'))
                      .fontColor(Theme.textPrimary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                    if (row.failure !== null && row.failure !== undefined && row.failure.length > 0 && !row.saved) {
                      Text(I18n.t('common_retry', '重试'))
                        .fontSize($r('sys.float.ohos_id_text_size_body2'))
                        .fontColor(Theme.accent)
                        .padding({ left: 12, top: 2, bottom: 2 })
                        .onClick(async () => {
                          await DownloadManager.retry(row.key);
                          this.refresh();
                        })
                    }
                  }
                  .width('100%')

                  Text(this.statusText(row))
                    .fontSize($r('sys.float.ohos_id_text_size_body3'))
                    .fontColor(row.saved ? Theme.success : ((row.failure !== null && row.failure !== undefined && row.failure.length > 0) ? Theme.danger : Theme.textMuted))
                    .width('100%')
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              }
            }, (row: DownloadPageRow) => row.key + '_' + (row.saved ? 's' : (row.failure !== null && row.failure !== undefined ? 'f' + row.failure : 'w')))
          }
          .width('100%')
          .borderRadius(Radius.group)
          .backgroundColor(Theme.bgCard)
          .clip(true)
          .divider(this.groupDivider())
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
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
