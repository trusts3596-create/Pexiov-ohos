import { safeToast, safeAlert, safeActionSheet } from '../components/HdUi';
import { HiddenRadius } from '../components/HiddenMediaWidgets';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { HiddenTheme } from '../components/HiddenMediaWidgets';
import { HdIcon, HD_ICON_FAVORITES, HD_ICON_FAVORITES_FILL } from '../components/HdIcon';
import { MediaItem, mediaItemKey, HistoryEntry } from '../model/Models';
import { HiddenMediaStore } from '../store/HiddenMediaStore';
import {
  HiddenPlayerController,
  PlayerCallbacks,
  SPEED_OPTIONS,
  SpeedOption,
} from '../player/HiddenPlayerController';

function formatMs(ms: number): string {
  const total = Math.max(0, Math.floor(ms / 1000));
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = total % 60;
  const mm = m < 10 ? '0' + m : '' + m;
  const ss = s < 10 ? '0' + s : '' + s;
  return h > 0 ? h + ':' + mm + ':' + ss : mm + ':' + ss;
}

/**
 * AVPlayer based player page for the hidden media extension.
 * Features: play/pause, seek, speed, volume, fullscreen/orientation, position memory,
 * playlist switching, subtitles (when supported), error & network interruption prompts.
 */
@Component
export struct HiddenPlayerPage {
  item: MediaItem = {
    id: '',
    title: '',
    sourceId: '',
    url: '',
    category: '',
    coverUrl: '',
    group: '',
    subtitleUrl: '',
  };
  onBack: () => void = () => {
  };
  private store: HiddenMediaStore = HiddenMediaStore.get();
  private controller: HiddenPlayerController | undefined = undefined;
  private xController: XComponentController = new XComponentController();
  private surfaceReady: boolean = false;
  private saveTick: number = 0;

  @State state: string = 'idle';
  @State positionMs: number = 0;
  @State durationMs: number = 0;
  @State seeking: boolean = false;
  @State seekValue: number = 0;
  @State speed: number = 1.0;
  @State volume: number = 1.0;
  @State favorite: boolean = false;
  @State errorText: string = '';
  @State buffering: boolean = false;
  @State landscape: boolean = false;
  @State playlist: MediaItem[] = [];
  @State currentKey: string = '';
  @State positionInitialized: boolean = false;

  aboutToAppear(): void {
    const prefs = this.store.playerPrefs();
    this.speed = prefs.speed;
    this.volume = prefs.volume;
    this.favorite = this.store.isFavorite(this.item);
    this.playlist = this.store.library();
    this.currentKey = mediaItemKey(this.item);
    this.controller = new HiddenPlayerController(this.buildCallbacks());
  }

  aboutToDisappear(): void {
    this.persistProgress(true);
    const c = this.controller;
    if (c !== undefined) {
      c.release();
    }
  }

  private buildCallbacks(): PlayerCallbacks {
    return {
      onState: (state: string) => {
        this.state = state;
        if (state === 'prepared') {
          this.errorText = '';
        }
        if (state === 'playing') {
          this.store.recordPlayed(this.item);
        }
      },
      onTime: (ms: number) => {
        if (!this.seeking) {
          this.positionMs = ms;
        }
        this.saveTick++;
        if (this.saveTick % 20 === 0) {
          this.persistProgress(false);
        }
      },
      onDuration: (ms: number) => {
        this.durationMs = ms;
      },
      onError: (code: number, message: string) => {
        this.errorText = '播放错误（' + code + '）：' + (message.length > 0 ? message : '媒体源不可达或格式不受支持');
        this.buffering = false;
      },
      onCompleted: () => {
        this.persistProgress(true);
      },
      onBuffering: (start: boolean) => {
        this.buffering = start;
      },
    };
  }

  private async startWithSurface(surfaceId: string): Promise<void> {
    const c = this.controller;
    if (c === undefined || this.surfaceReady) {
      return;
    }
    this.surfaceReady = true;
    try {
      await c.init(surfaceId);
      const prefs = this.store.playerPrefs();
      const start = prefs.rememberPosition ? this.store.getProgress(this.item) : 0;
      this.positionMs = start;
      await c.open(this.item.url, start);
      await c.setSpeed(this.speed);
      await c.setVolume(this.volume);
    } catch (e) {
      this.errorText = '播放器初始化失败：' + JSON.stringify(e);
    }
  }

  private async playCurrent(): Promise<void> {
    const c = this.controller;
    if (c === undefined) {
      return;
    }
    this.errorText = '';
    try {
      await c.play();
    } catch (e) {
      this.errorText = '无法开始播放：' + JSON.stringify(e);
    }
  }

  private async retry(): Promise<void> {
    const c = this.controller;
    if (c === undefined) {
      return;
    }
    this.errorText = '';
    this.positionMs = 0;
    try {
      await c.open(this.item.url, 0);
      await this.playCurrent();
    } catch (e) {
      this.errorText = '重试失败：' + JSON.stringify(e);
    }
  }

  private persistProgress(force: boolean): void {
    const prefs = this.store.playerPrefs();
    if (!prefs.rememberPosition && !force) {
      return;
    }
    if (this.durationMs > 0 && this.positionMs > 0) {
      this.store.saveProgress(this.item, this.positionMs, this.durationMs);
    }
  }

  private async switchItem(next: MediaItem): Promise<void> {
    if (mediaItemKey(next) === this.currentKey) {
      return;
    }
    this.persistProgress(true);
    const c = this.controller;
    if (c === undefined) {
      return;
    }
    this.item = next;
    this.currentKey = mediaItemKey(next);
    this.favorite = this.store.isFavorite(next);
    this.positionMs = 0;
    this.durationMs = 0;
    this.errorText = '';
    const prefs = this.store.playerPrefs();
    const start = prefs.rememberPosition ? this.store.getProgress(next) : 0;
    try {
      await c.open(next.url, start);
    } catch (e) {
      this.errorText = '切换失败：' + JSON.stringify(e);
    }
  }

  private async toggleOrientation(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const win = await window.getLastWindow(context);
      this.landscape = !this.landscape;
      await win.setPreferredOrientation(this.landscape ? window.Orientation.LANDSCAPE : window.Orientation.PORTRAIT);
    } catch (e) {
      safeToast(this.getUIContext(), '当前设备不支持切换方向');
    }
  }

  private showSpeedPicker(): void {
    const sheets: SheetInfo[] = SPEED_OPTIONS.map((opt: SpeedOption) => {
      const info: SheetInfo = {
        title: opt.label,
        action: () => {
          this.speed = opt.value;
          const c = this.controller;
          if (c !== undefined) {
            c.setSpeed(opt.value).catch(() => {
            });
          }
          this.store.savePlayerPrefs(this.speed, this.volume, this.store.playerPrefs().rememberPosition, this.store.playerPrefs().autoPlay);
        },
      };
      return info;
    });
    safeActionSheet(this.getUIContext(), {
      title: '播放速度',
      message: '选择播放倍速',
      sheets: sheets,
    });
  }

  build() {
    Column() {
      // Video surface
      Stack() {
        XComponent({ id: 'hidden_player_surface', type: XComponentType.SURFACE, controller: this.xController })
          .width('100%')
          .height('100%')
          .onLoad(() => {
            const surfaceId = this.xController.getXComponentSurfaceId();
            this.startWithSurface(surfaceId);
          })

        if (this.errorText.length > 0) {
          Column({ space: 12 }) {
            Text('无法播放')
              .fontSize(16)
              .fontColor(HiddenTheme.textPrimary)
              .fontWeight(FontWeight.Medium)
            Text(this.errorText)
              .fontSize(12)
              .fontColor(HiddenTheme.textSecondary)
              .textAlign(TextAlign.Center)
            Row({ space: 12 }) {
              Button('重试')
                .fontSize(13)
                .backgroundColor(HiddenTheme.accentStrong)
                .onClick(() => {
                  this.retry();
                })
              Button('返回')
                .fontSize(13)
                .backgroundColor(HiddenTheme.card)
                .fontColor(HiddenTheme.textPrimary)
                .onClick(() => {
                  this.persistProgress(true);
                  this.onBack();
                })
            }
          }
          .padding(20)
          .borderRadius(HiddenRadius.medium)
          .backgroundColor('#CC000000')
          .width('80%')
        }

        if (this.buffering && this.errorText.length === 0) {
          Text('缓冲中…')
            .fontSize(13)
            .fontColor(HiddenTheme.textPrimary)
            .padding(10)
            .borderRadius(HiddenRadius.small)
            .backgroundColor('#99000000')
        }
      }
      .width('100%')
      .height(this.landscape ? '62%' : '42%')
      .backgroundColor(Color.Black)

      // Title + meta
      Row() {
        Column() {
          Text(this.item.title.length > 0 ? this.item.title : '未命名媒体')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(HiddenTheme.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('来源：' + this.item.group + ' · 分类：' + this.item.category)
            .fontSize(12)
            .fontColor(HiddenTheme.textSecondary)
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button() {
          Row({ space: 4 }) {
            HdIcon({
              name: this.favorite ? HD_ICON_FAVORITES_FILL : HD_ICON_FAVORITES,
              iconSize: 13,
              color: this.favorite ? HiddenTheme.accent : HiddenTheme.textPrimary,
            })
            Text(this.favorite ? '已收藏' : '收藏')
              .fontSize(12)
              .fontColor(this.favorite ? HiddenTheme.accent : HiddenTheme.textPrimary)
          }
        }
        .height(30)
        .padding({ left: 8, right: 8 })
        .backgroundColor(HiddenTheme.card)
        .onClick(async () => {
          this.favorite = await this.store.toggleFavorite(this.item);
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 4 })

      // Seek bar
      Column() {
        Slider({
          value: this.seeking ? this.seekValue : this.positionMs,
          min: 0,
          max: this.durationMs > 0 ? this.durationMs : 1,
          step: 1,
        })
          .blockColor(HiddenTheme.accent)
          .trackColor(HiddenTheme.cardBorder)
          .selectedColor(HiddenTheme.accent)
          .onChange((value: number, mode: SliderChangeMode) => {
            if (mode === SliderChangeMode.Begin || mode === SliderChangeMode.Moving) {
              this.seeking = true;
              this.seekValue = value;
            } else if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
              this.seeking = false;
              this.positionMs = value;
              const c = this.controller;
              if (c !== undefined) {
                c.seekTo(value).catch(() => {
                });
              }
            }
          })
        Row() {
          Text(formatMs(this.seeking ? this.seekValue : this.positionMs))
            .fontSize(12)
            .fontColor(HiddenTheme.textSecondary)
          Blank()
          Text(formatMs(this.durationMs))
            .fontSize(12)
            .fontColor(HiddenTheme.textSecondary)
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
      .width('100%')

      // Controls
      Row({ space: 10 }) {
        Button('-10s')
          .fontSize(12)
          .height(34)
          .backgroundColor(HiddenTheme.card)
          .fontColor(HiddenTheme.textPrimary)
          .onClick(() => {
            const target = Math.max(0, this.positionMs - 10000);
            this.positionMs = target;
            const c = this.controller;
            if (c !== undefined) {
              c.seekTo(target).catch(() => {
              });
            }
          })
        Button(this.state === 'playing' ? '暂停' : '播放')
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .backgroundColor(HiddenTheme.accentStrong)
          .onClick(async () => {
            const c = this.controller;
            if (c === undefined) {
              return;
            }
            if (c.currentState() === 'idle' || c.currentState() === 'initialized' || c.currentState() === 'prepared') {
              await this.playCurrent();
            } else {
              await c.togglePlay();
            }
          })
        Button('+10s')
          .fontSize(12)
          .height(34)
          .backgroundColor(HiddenTheme.card)
          .fontColor(HiddenTheme.textPrimary)
          .onClick(() => {
            const target = Math.min(this.durationMs > 0 ? this.durationMs : this.positionMs + 10000, this.positionMs + 10000);
            this.positionMs = target;
            const c = this.controller;
            if (c !== undefined) {
              c.seekTo(target).catch(() => {
              });
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 4 })

      Row({ space: 10 }) {
        Button(this.speed.toFixed(2) + 'x')
          .fontSize(12)
          .height(30)
          .backgroundColor(HiddenTheme.card)
          .fontColor(HiddenTheme.textPrimary)
          .onClick(() => this.showSpeedPicker())
        Text('音量')
          .fontSize(12)
          .fontColor(HiddenTheme.textSecondary)
        Slider({
          value: this.volume * 100,
          min: 0,
          max: 100,
          step: 1,
        })
          .layoutWeight(1)
          .blockColor(HiddenTheme.accent)
          .trackColor(HiddenTheme.cardBorder)
          .selectedColor(HiddenTheme.accent)
          .onChange((value: number) => {
            this.volume = value / 100;
            const c = this.controller;
            if (c !== undefined) {
              c.setVolume(this.volume).catch(() => {
              });
            }
          })
        Button(this.landscape ? '竖屏' : '全屏')
          .fontSize(12)
          .height(30)
          .backgroundColor(HiddenTheme.card)
          .fontColor(HiddenTheme.textPrimary)
          .onClick(() => {
            this.toggleOrientation();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 6 })

      // Playlist
      Text('播放列表（' + this.playlist.length + '）')
        .fontSize(12)
        .fontColor(HiddenTheme.textSecondary)
        .width('100%')
        .padding({ left: 16, top: 4, bottom: 4 })
      List({ space: 8 }) {
        ForEach(this.playlist, (entry: MediaItem) => {
          ListItem() {
            Row() {
              Text(entry.title)
                .fontSize(13)
                .fontColor(mediaItemKey(entry) === this.currentKey ? HiddenTheme.accent : HiddenTheme.textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Text(entry.group)
                .fontSize(11)
                .fontColor(HiddenTheme.textSecondary)
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .borderRadius(HiddenRadius.small)
            .backgroundColor(mediaItemKey(entry) === this.currentKey ? '#335B8DEF' : HiddenTheme.card)
            .onClick(() => {
              this.switchItem(entry);
            })
          }
        }, (entry: MediaItem) => mediaItemKey(entry))
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 12 })
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HiddenTheme.bgTop)
  }
}
