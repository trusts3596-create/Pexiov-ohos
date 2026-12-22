import { image } from '@kit.ImageKit';
import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { emptyIllust } from '../common/Defaults';
import { Illust } from '../common/Types';
import { ImageLoader } from '../common/ImageLoader';
import { DownloadManager } from '../services/DownloadManager';
import { Radius } from '../common/Radius';
import { HeroAnchor } from '../common/Hero';
import { Prefs } from '../common/Prefs';
import { Haptics } from '../common/Haptics';
import { Motion } from '../common/Motion';
import { Theme } from '../components/Glass';
import { Icon, ICON_DOWNLOAD } from '../components/Icon';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';

/** 看图页：多图翻页、双指缩放、下滑退场、系统分享/下载、原图候选下载、漫画阅读。 */
@Component
export struct ViewerPage {
  illust: Illust = emptyIllust();
  /** 共享元素锚点：与详情封面/来源卡片同 ID 时，退场几何回退；否则淡出降级。 */
  heroId: string = '';
  onBack: () => void = () => {
  };
  @StorageProp('heroExitDim') @Watch('onHeroExit') heroExitDim: number = 1;
  @StorageProp('heroFallback') heroFallback: number = 0;
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @State index: number = 0;
  @State pixel: image.PixelMap | undefined = undefined;
  @State loadingImage: boolean = false;
  @State imageError: string = '';
  @State zoom: number = 1.0;
  @State saving: boolean = false;
  @State dragY: number = 0;
  @State dragDim: number = 1;
  @State heroDim: number = 1;
  @State heroScale: number = 1;
  @State imgRatio: number = 0;
  @State imgAlpha: number = 1;
  @State stageW: number = 0;
  @State stageH: number = 0;
  private baseScale: number = 1.0;
  private errorToken: number = 0;
  /** 当前 pin 住的图片 URL：防 ImageLoader 淘汰已上屏的 PixelMap。 */
  private pinnedUrl: string = '';
  private disposed: boolean = false;

  aboutToAppear(): void {
    this.disposed = false;
    if (this.heroId.length > 0 && !HeroAnchor.coverAlive(this.heroId)) {
      AppStorage.setOrCreate('heroFallback', 1);
      this.heroDim = 0;
      this.heroScale = 0.92;
    }
    this.restoreAndLoad();
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.errorToken++;
    this.switchPin('');
  }

  /** 状态恢复兜底：内存 → 持久化 Prefs → 首页，页码越界自动回落。 */
  private async restoreAndLoad(): Promise<void> {
    const restoreToken = ++this.errorToken;
    const total = this.pageCount();
    let start = 0;
    const mem = AppStorage.get<number>('viewerIdx_' + this.illust.id);
    if (mem !== undefined && mem >= 0 && mem < total) {
      start = Math.floor(mem);
    } else {
      const raw = await Prefs.getString('viewer_idx_' + this.illust.id, '');
      if (this.disposed || restoreToken !== this.errorToken) {
        return;
      }
      const n = raw.length > 0 ? Number(raw) : -1;
      if (n >= 0 && n < total) {
        start = Math.floor(n);
      }
    }
    if (!this.disposed && restoreToken === this.errorToken) {
      this.loadPage(start);
    }
  }

  onHeroExit(): void {
    this.heroDim = this.heroExitDim;
    this.heroScale = 0.92 + 0.08 * this.heroExitDim;
  }

  private geoId(): string {
    return this.heroId.length > 0 ? this.heroId : 'viewer_solo_' + this.illust.id;
  }

  private pageUrl(index: number): string {
    if (this.illust.pageUrls.length > index) {
      return this.illust.pageUrls[index];
    }
    const a = this.illust;
    const base = a.masterUrl.length > 0 ? a.masterUrl : (a.coverUrl.length > 0 ? a.coverUrl : a.thumbUrl);
    return base.replace(new RegExp('_p\\d+_'), '_p' + index + '_');
  }

  private applyPixel(pm: image.PixelMap, fade: boolean): void {
    try {
      const info = pm.getImageInfoSync();
      if (info.size.width > 0 && info.size.height > 0) {
        this.imgRatio = info.size.width / info.size.height;
      }
    } catch (e) {
    }
    if (fade && this.pixel !== undefined) {
      this.imgAlpha = 0;
      this.pixel = pm;
      this.getUIContext().animateTo({ duration: Motion.IMG_SWAP_MS, curve: Curve.EaseOut }, () => {
        this.imgAlpha = 1;
      });
    } else {
      this.pixel = pm;
      this.imgAlpha = 1;
    }
  }

  /** 主图按实际像素比例居中适配视口：宽屏下节点矩形即绘制矩形，退场锚点不飞偏。 */
  private fitWidth(): Length {
    const w = this.stageW;
    const h = this.stageH;
    if (w <= 0 || h <= 0) {
      return '100%';
    }
    const ratio = this.imgRatio > 0 ? this.imgRatio : 0.72;
    return w / h > ratio ? h * ratio : w;
  }

  private fitHeight(): Length {
    const w = this.stageW;
    const h = this.stageH;
    if (w <= 0 || h <= 0) {
      return '100%';
    }
    const ratio = this.imgRatio > 0 ? this.imgRatio : 0.72;
    return w / h > ratio ? h : w / ratio;
  }

  private switchPin(url: string): void {
    if (url === this.pinnedUrl) {
      return;
    }
    if (url.length > 0) {
      ImageLoader.pin(url);
    }
    const old = this.pinnedUrl;
    this.pinnedUrl = url;
    if (old.length > 0) {
      ImageLoader.unpin(old);
    }
  }

  private async loadPage(index: number): Promise<void> {
    this.index = index;
    const token = ++this.errorToken;
    AppStorage.setOrCreate('viewerIdx_' + this.illust.id, index);
    Prefs.putString('viewer_idx_' + this.illust.id, '' + index);
    this.zoom = 1.0;
    this.imageError = '';
    const url = this.pageUrl(index);
    // 首帧接力：同 URL 或详情已缓存的封面同步上屏，高清就绪后再淡入替换，避免闪占位。
    let cachedUrl = url;
    let cached = ImageLoader.peek(url);
    if (cached === undefined && index === 0) {
      const cover = this.illust.masterUrl.length > 0 ? this.illust.masterUrl : (this.illust.coverUrl.length > 0 ? this.illust.coverUrl : this.illust.thumbUrl);
      cached = ImageLoader.peek(cover);
      if (cached !== undefined) {
        cachedUrl = cover;
      }
    }
    if (cached !== undefined) {
      this.applyPixel(cached, false);
      this.switchPin(cachedUrl);
      this.loadingImage = false;
    } else {
      this.loadingImage = true;
    }
    try {
      const pm = await ImageLoader.load(url);
      if (token !== this.errorToken || this.disposed) {
        return;
      }
      if (pm !== undefined) {
        this.applyPixel(pm, this.pixel !== undefined && pm !== this.pixel);
        this.switchPin(url);
        this.prefetchNext(index);
      } else if (cached === undefined) {
        this.pixel = undefined;
        this.switchPin('');
        // 失败态防抖：弱网下延迟 260ms 再显示错误，若期间已换页/成功则忽略。
        setTimeout(() => {
          if (token === this.errorToken && !this.disposed && this.pixel === undefined) {
            this.imageError = '图片加载失败（可能需要重试或当前网络无法访问 i.pximg.net）';
          }
        }, 260);
      }
    } finally {
      if (token === this.errorToken) {
        this.loadingImage = false;
      }
    }
  }

  /** 静默预取下一页：命中缓存后翻页零等待；失败静默不提示。 */
  private prefetchNext(index: number): void {
    if (index + 1 >= this.pageCount()) {
      return;
    }
    ImageLoader.load(this.pageUrl(index + 1));
  }

  private async saveCurrent(): Promise<void> {
    if (this.saving) {
      return;
    }
    Haptics.light();
    this.saving = true;
    try {
      const added = await DownloadManager.enqueueIllust(this.illust, [this.index]);
      safeToast(this.getUIContext(), added > 0 ? '已加入下载队列（原图候选会自动回退）' : '该页已在队列中');
    } finally {
      this.saving = false;
    }
  }

  /** 把当前页 PixelMap 打成 JPEG 写入应用缓存，返回文件 URI；失败返回空串。 */
  private async packShareImage(ctx: common.UIAbilityContext): Promise<string> {
    if (this.pixel === undefined) {
      return '';
    }
    const packer = image.createImagePacker();
    try {
      const buf: ArrayBuffer = await packer.packToData(this.pixel, { format: 'image/jpeg', quality: 95 });
      const path = ctx.cacheDir + '/share_' + this.illust.id + '_' + this.index + '.jpg';
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, buf);
      fs.closeSync(file);
      return fileUri.getUriFromPath(path);
    } catch (e) {
      return '';
    } finally {
      try {
        packer.release();
      } catch (e) {
      }
    }
  }

  /** 系统分享面板：优先分享当前页图片文件，失败回退分享作品链接文本。 */
  private async shareCurrent(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const title = this.illust.title.length > 0 ? this.illust.title : 'Pixiv 作品';
      const uri = await this.packShareImage(ctx);
      if (uri.length > 0) {
        try {
          const imgData = new systemShare.SharedData({ utd: 'general.jpeg', uri: uri, title: title });
          const imgController = new systemShare.ShareController(imgData);
          await imgController.show(ctx, {
            previewMode: systemShare.SharePreviewMode.DEFAULT,
            selectionMode: systemShare.SelectionMode.SINGLE,
          });
          return;
        } catch (e) {
        }
      }
      const url = 'https://www.pixiv.net/artworks/' + this.illust.id;
      const data = new systemShare.SharedData({ utd: 'general.plain-text', content: url, title: title });
      const controller = new systemShare.ShareController(data);
      await controller.show(ctx, {
        previewMode: systemShare.SharePreviewMode.DEFAULT,
        selectionMode: systemShare.SelectionMode.SINGLE,
      });
    } catch (e) {
      safeToast(this.getUIContext(), '无法调起系统分享');
    }
  }

  private springBack(): void {
    this.getUIContext().animateTo({ duration: Motion.SWIPE_SETTLE_MS, curve: Curve.EaseOut }, () => {
      this.dragY = 0;
      this.dragDim = 1;
    });
  }

  private finishDismiss(): void {
    this.getUIContext().animateTo({ duration: Motion.SWIPE_DISMISS_MS, curve: Curve.EaseIn }, () => {
      this.dragY = 700;
      this.dragDim = 0;
    });
    setTimeout(() => {
      this.onBack();
    }, Motion.SWIPE_DISMISS_MS + 10);
  }

  private pageCount(): number {
    return Math.max(1, this.illust.pageUrls.length > 0 ? this.illust.pageUrls.length : this.illust.pageCount);
  }

  build() {
    Column() {
      Row() {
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
            .width(this.fitWidth())
            .height(this.fitHeight())
            .objectFit(ImageFit.Contain)
            .borderRadius(Radius.medium)
            .clip(true)
            .geometryTransition(this.heroFallback > 0 ? '' : this.geoId(), { follow: true })
            .opacity(this.heroDim * this.imgAlpha)
            .scale({ x: this.zoom * this.heroScale, y: this.zoom * this.heroScale })
            .onAppear(() => {
              if (this.heroDim < 1) {
                this.getUIContext().animateTo({ duration: Motion.FALLBACK_IN_MS, curve: Curve.EaseOut }, () => {
                  this.heroDim = 1;
                  this.heroScale = 1;
                });
                setTimeout(() => {
                  if (this.heroDim >= 0.999) {
                    AppStorage.setOrCreate('heroFallback', 0);
                  }
                }, Motion.FALLBACK_IN_MS + 20);
              }
            })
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
        // 分享入口悬浮在看图区右下角，不改动顶栏页码与下载入口布局。
        Row() {
          Text('分享')
            .fontSize(13)
            .fontColor(Color.White)
            .padding({ left: 14, right: 14, top: 7, bottom: 7 })
        }
        .backgroundColor('#80000000')
        .borderRadius(Radius.capsule)
        .position({ right: 16, bottom: 14 })
        .onClick(() => {
          this.shareCurrent();
        })
      }
      .layoutWeight(1)
      .width('100%')
      .margin({ bottom: 10 })
      .backgroundColor(Color.Black)
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.stageW = Number(newValue.width);
        this.stageH = Number(newValue.height);
      })
      .gesture(
        PanGesture({ direction: PanDirection.Vertical, distance: 8 })
          .onActionStart(() => {
            if (this.zoom > 1.05) {
              this.dragY = 0;
              this.dragDim = 1;
            }
          })
          .onActionUpdate((event: GestureEvent) => {
            if (this.zoom > 1.05) {
              return;
            }
            const dy = event.offsetY;
            if (dy <= 0) {
              this.dragY = 0;
              this.dragDim = 1;
            } else {
              this.dragY = dy;
              this.dragDim = Math.max(0.35, 1 - dy / 700);
            }
          })
          .onActionEnd((event: GestureEvent) => {
            if (this.zoom > 1.05) {
              return;
            }
            if (this.dragY > 140 || Math.abs(event.velocityY) > 900) {
              this.finishDismiss();
            } else {
              this.springBack();
            }
          })
          .onActionCancel(() => {
            if (this.zoom <= 1.05) {
              this.springBack();
            }
          }),
      )

      Row({ space: 12 }) {
        if (this.pageCount() > 1) {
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
        }
        Button(this.zoom > 1.0 ? '还原缩放' : '双指可缩放')
          .fontSize(12)
          .layoutWeight(1)
          .backgroundColor(this.pageCount() > 1 ? Theme.glass : Theme.glassStrong)
          .fontColor(this.pageCount() > 1 ? Theme.textSecondary : Theme.textPrimary)
          .onClick(() => {
            this.zoom = 1.0;
            this.baseScale = 1.0;
          })
        if (this.pageCount() > 1) {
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
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: Math.max(this.bottomIndicatorHeight, 0) + 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bgTop)
    .translate({ y: this.dragY })
    .opacity(this.dragDim)
  }
}
