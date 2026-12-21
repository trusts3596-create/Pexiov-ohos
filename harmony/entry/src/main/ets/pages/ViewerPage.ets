import { promptAction } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { emptyIllust } from '../common/Defaults';
import { Illust } from '../common/Types';
import { ImageLoader } from '../common/ImageLoader';
import { DownloadManager } from '../services/DownloadManager';
import { Theme } from '../components/Glass';
import { BackAction, Icon, ICON_DOWNLOAD } from '../components/Icon';

/** 看图页：多图翻页、双指缩放、原图候选下载、漫画阅读（连续竖读 / 左右翻页）。 */
@Component
export struct ViewerPage {
  illust: Illust = emptyIllust();
  onBack: () => void = () => {
  };
  @State index: number = 0;
  @State pixel: image.PixelMap | undefined = undefined;
  @State loadingImage: boolean = false;
  @State imageError: string = '';
  @State zoom: number = 1.0;
  @State saving: boolean = false;
  private baseScale: number = 1.0;

  aboutToAppear(): void {
    this.loadPage(0);
  }

  private pageUrl(index: number): string {
    if (this.illust.pageUrls.length > index) {
      return this.illust.pageUrls[index];
    }
    const a = this.illust;
    const base = a.masterUrl.length > 0 ? a.masterUrl : (a.coverUrl.length > 0 ? a.coverUrl : a.thumbUrl);
    return base.replace(new RegExp('_p\\d+_'), '_p' + index + '_');
  }

  private async loadPage(index: number): Promise<void> {
    this.index = index;
    this.zoom = 1.0;
    this.pixel = undefined;
    this.imageError = '';
    this.loadingImage = true;
    try {
      const url = this.pageUrl(index);
      const pm = await ImageLoader.load(url);
      if (pm !== undefined) {
        this.pixel = pm;
      } else {
        this.imageError = '图片加载失败（可能需要重试或当前网络无法访问 i.pximg.net）';
      }
    } finally {
      this.loadingImage = false;
    }
  }

  private async saveCurrent(): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;
    try {
      const added = await DownloadManager.enqueueIllust(this.illust, [this.index]);
      promptAction.showToast({ message: added > 0 ? '已加入下载队列（原图候选会自动回退）' : '该页已在队列中' });
    } finally {
      this.saving = false;
    }
  }

  private pageCount(): number {
    return Math.max(1, this.illust.pageUrls.length > 0 ? this.illust.pageUrls.length : this.illust.pageCount);
  }

  build() {
    Column() {
      Row() {
        BackAction({
          onTap: () => {
            this.onBack();
          },
        })
        Blank()
        Text((this.index + 1) + ' / ' + this.pageCount())
          .fontSize(13)
          .fontColor(Theme.textPrimary)
        Blank()
        Row({ space: 4 }) {
          Icon({ name: ICON_DOWNLOAD, iconSize: 15, color: Theme.accent })
          Text(this.saving ? '入队中…' : '下载本页')
            .fontSize(13)
            .fontColor(Theme.accent)
        }
        .padding({ left: 4, right: 4, top: 6, bottom: 6 })
        .onClick(() => {
          this.saveCurrent();
        })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 4 })

      Stack() {
        if (this.pixel !== undefined) {
          Image(this.pixel)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Contain)
            .scale({ x: this.zoom, y: this.zoom })
            .gesture(
              PinchGesture({ fingers: 2, distance: 1 })
                .onActionStart(() => {
                  this.baseScale = this.zoom;
                })
                .onActionUpdate((event: GestureEvent) => {
                  const next = this.baseScale * event.scale;
                  this.zoom = Math.max(1.0, Math.min(4.0, next));
                })
                .onActionEnd(() => {
                  if (this.zoom < 1.05) {
                    this.zoom = 1.0;
                    this.baseScale = 1.0;
                  }
                }),
            )
        } else if (this.loadingImage) {
          Column({ space: 10 }) {
            LoadingProgress().width(32).height(32).color(Theme.accent)
            if (this.illust.isUgoira) {
              Text('动图逐帧播放暂未启用，当前显示首帧').fontSize(11).fontColor(Theme.textMuted)
            }
          }
        } else {
          Column({ space: 10 }) {
            Text(this.imageError)
              .fontSize(13)
              .fontColor(Theme.textSecondary)
              .textAlign(TextAlign.Center)
            Button('重试')
              .fontSize(13)
              .backgroundColor(Theme.accentStrong)
              .onClick(() => {
                this.loadPage(this.index);
              })
          }
          .padding(20)
        }
      }
      .layoutWeight(1)
      .width('100%')
      .backgroundColor(Color.Black)

      Row({ space: 12 }) {
        Button('上一页')
          .fontSize(13)
          .layoutWeight(1)
          .backgroundColor(Theme.glassStrong)
          .fontColor(Theme.textPrimary)
          .enabled(this.index > 0)
          .onClick(() => {
            if (this.index > 0) {
              this.loadPage(this.index - 1);
            }
          })
        Button(this.zoom > 1.0 ? '还原缩放' : '双指可缩放')
          .fontSize(12)
          .layoutWeight(1)
          .backgroundColor(Theme.glass)
          .fontColor(Theme.textSecondary)
          .onClick(() => {
            this.zoom = 1.0;
            this.baseScale = 1.0;
          })
        Button('下一页')
          .fontSize(13)
          .layoutWeight(1)
          .backgroundColor(Theme.accentStrong)
          .enabled(this.index < this.pageCount() - 1)
          .onClick(() => {
            if (this.index < this.pageCount() - 1) {
              this.loadPage(this.index + 1);
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bgTop)
  }
}
