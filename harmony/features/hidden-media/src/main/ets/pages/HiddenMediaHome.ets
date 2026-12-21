import { promptAction } from '@kit.ArkUI';
import { HiddenRadius } from '../components/HiddenMediaWidgets';
import { HiddenTheme } from '../components/HiddenMediaWidgets';
import { HdIcon, HD_ICON_BACK, HD_ICON_CLOSE, HD_ICON_FAVORITES, HD_ICON_FAVORITES_FILL } from '../components/HdIcon';
import { HistoryEntry, MediaItem, MediaSourceConfig, mediaItemKey } from '../model/Models';
import { HiddenMediaStore } from '../store/HiddenMediaStore';
import { registerBuiltinMediaSources } from '../source/MediaSourceRegistry';
import { HiddenSourcesPage } from './HiddenSourcesPage';
import { HiddenPlayerPage } from './HiddenPlayerPage';

/**
 * Hidden media extension home: isolated library, favorites, history, source management entry
 * and the AVPlayer page. Styling follows Pexiov's liquid-glass direction while living in its own
 * HAR module so it never couples with Pixiv business code.
 */
@Component
export struct HiddenMediaHome {
  onBack: () => void = () => {
  };
  /** Lets the host shell route system back to the internal sub-page first (player/sources -> home). */
  onBackHandler: (handler: () => boolean) => void = () => {
  };
  private store: HiddenMediaStore = HiddenMediaStore.get();
  @State mode: string = 'home'; // home | sources | player
  @State tab: number = 0; // 0 媒体库 1 收藏 2 历史
  @State library: MediaItem[] = [];
  @State favorites: MediaItem[] = [];
  @State history: HistoryEntry[] = [];
  @State sourceCount: number = 0;
  @State enabledSources: number = 0;
  @State playingItem: MediaItem = {
    id: '',
    title: '',
    sourceId: '',
    url: '',
    category: '',
    coverUrl: '',
    group: '',
    subtitleUrl: '',
  };
  @State keyword: string = '';

  aboutToAppear(): void {
    registerBuiltinMediaSources();
    this.reload();
    this.onBackHandler(() => {
      if (this.mode !== 'home') {
        this.mode = 'home';
        this.reload();
        return true;
      }
      return false;
    });
  }

  private reload(): void {
    this.library = this.store.library();
    this.favorites = this.store.favorites();
    this.history = this.store.history();
    const sources: MediaSourceConfig[] = this.store.listSources();
    this.sourceCount = sources.length;
    this.enabledSources = sources.filter((s: MediaSourceConfig) => s.enabled).length;
  }

  private filtered(items: MediaItem[]): MediaItem[] {
    const kw = this.keyword.trim().toLowerCase();
    if (kw.length === 0) {
      return items;
    }
    return items.filter((item: MediaItem) =>
      item.title.toLowerCase().includes(kw) || item.group.toLowerCase().includes(kw) ||
      item.category.toLowerCase().includes(kw));
  }

  private openPlayer(item: MediaItem): void {
    this.playingItem = item;
    this.mode = 'player';
  }

  @Builder
  itemRow(item: MediaItem) {
    Row({ space: 10 }) {
      Column({ space: 3 }) {
        Text(item.title.length > 0 ? item.title : '未命名媒体')
          .fontSize(14)
          .fontColor(HiddenTheme.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(item.group + ' · ' + item.category + ' · ' + item.url.substring(0, Math.min(item.url.length, 48)))
          .fontSize(11)
          .fontColor(HiddenTheme.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row() {
        HdIcon({
          name: this.store.isFavorite(item) ? HD_ICON_FAVORITES_FILL : HD_ICON_FAVORITES,
          iconSize: 18,
          color: HiddenTheme.accent,
        })
      }
      .padding(6)
      .onClick(async () => {
        await this.store.toggleFavorite(item);
        this.reload();
      })
      Row() {
        HdIcon({ name: HD_ICON_CLOSE, iconSize: 13, color: HiddenTheme.textSecondary })
      }
      .padding(7)
      .onClick(() => {
          AlertDialog.show({
            title: '移除媒体条目',
            message: '从媒体库移除「' + item.title + '」？（不会删除源文件）',
            primaryButton: {
              value: '取消',
              action: () => {
              },
            },
            secondaryButton: {
              value: '移除',
              fontColor: HiddenTheme.danger,
              action: async () => {
                await this.store.removeItem(item);
                this.reload();
              },
            },
          });
        })
    }
    .width('100%')
    .padding({ left: 12, right: 8, top: 10, bottom: 10 })
    .borderRadius(HiddenRadius.medium)
    .backgroundColor(HiddenTheme.card)
    .border({ width: 1, color: HiddenTheme.cardBorder })
    .onClick(() => {
      this.openPlayer(item);
    })
  }

  build() {
    Stack() {
      if (this.mode === 'sources') {
        HiddenSourcesPage({
          onBack: () => {
            this.mode = 'home';
            this.reload();
          },
          onItemsAdded: (count: number) => {
            if (count > 0) {
              promptAction.showToast({ message: '已新增 ' + count + ' 条媒体' });
            }
          },
        })
      } else if (this.mode === 'player') {
        HiddenPlayerPage({
          item: this.playingItem,
          onBack: () => {
            this.mode = 'home';
            this.reload();
          },
        })
      } else {
        Column() {
          Row() {
            Row({ space: 2 }) {
              HdIcon({ name: HD_ICON_BACK, iconSize: 18, color: HiddenTheme.accent })
              Text('返回')
                .fontSize(16)
                .fontColor(HiddenTheme.accent)
            }
            .padding({ left: 2, right: 8, top: 6, bottom: 6 })
            .onClick(() => this.onBack())
            Text('隐藏媒体')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(HiddenTheme.textPrimary)
              .margin({ left: 4 })
            Blank()
            Button('媒体源 ' + this.enabledSources + '/' + this.sourceCount)
              .fontSize(12)
              .height(32)
              .backgroundColor(HiddenTheme.accentStrong)
              .onClick(() => {
                this.mode = 'sources';
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 8 })

          if (!this.store.isEnabled()) {
            Column({ space: 10 }) {
              Text('隐藏媒体扩展尚未启用')
                .fontSize(15)
                .fontColor(HiddenTheme.textPrimary)
              Text('该扩展是独立的本地媒体库与播放器，仅用于播放本地视频或你合法授权访问的在线地址；与 Pixiv 的收藏、历史、设置完全隔离。启用前请确认你已了解并遵守当地法律与内容分级要求。')
                .fontSize(12)
                .fontColor(HiddenTheme.textSecondary)
              Button('启用隐藏媒体扩展')
                .fontSize(13)
                .backgroundColor(HiddenTheme.accentStrong)
                .onClick(async () => {
                  await this.store.setEnabled(true);
                  promptAction.showToast({ message: '已启用隐藏媒体扩展' });
                  this.reload();
                })
            }
            .padding(16)
            .borderRadius(HiddenRadius.medium)
            .backgroundColor(HiddenTheme.card)
            .width('90%')
          } else {
            Row({ space: 8 }) {
              Text('媒体库')
                .fontSize(13)
                .fontColor(this.tab === 0 ? Color.White : HiddenTheme.textSecondary)
                .backgroundColor(this.tab === 0 ? HiddenTheme.accentStrong : HiddenTheme.card)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .borderRadius(HiddenRadius.capsule)
                .onClick(() => {
                  this.tab = 0;
                })
              Text('收藏 ' + this.favorites.length)
                .fontSize(13)
                .fontColor(this.tab === 1 ? Color.White : HiddenTheme.textSecondary)
                .backgroundColor(this.tab === 1 ? HiddenTheme.accentStrong : HiddenTheme.card)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .borderRadius(HiddenRadius.capsule)
                .onClick(() => {
                  this.tab = 1;
                })
              Text('历史 ' + this.history.length)
                .fontSize(13)
                .fontColor(this.tab === 2 ? Color.White : HiddenTheme.textSecondary)
                .backgroundColor(this.tab === 2 ? HiddenTheme.accentStrong : HiddenTheme.card)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .borderRadius(HiddenRadius.capsule)
                .onClick(() => {
                  this.tab = 2;
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, bottom: 6 })

            if (this.tab === 0) {
              TextInput({ placeholder: '搜索媒体库标题 / 分类', text: this.keyword })
                .margin({ left: 16, right: 16, bottom: 6 })
                .onChange((value: string) => {
                  this.keyword = value;
                })
            }

            if (this.tab === 0) {
              if (this.library.length === 0) {
                Text('媒体库为空。\n进入「媒体源」添加你合法授权的本地或在线地址，解析后即可在这里播放。')
                  .fontSize(13)
                  .fontColor(HiddenTheme.textSecondary)
                  .padding(20)
              } else {
                List({ space: 8 }) {
                  ForEach(this.filtered(this.library), (item: MediaItem) => {
                    ListItem() {
                      this.itemRow(item)
                    }
                  }, (item: MediaItem) => mediaItemKey(item))
                }
                .layoutWeight(1)
                .width('100%')
                .padding({ left: 16, right: 16, bottom: 12 })
                .scrollBar(BarState.Off)
              }
            } else if (this.tab === 1) {
              if (this.favorites.length === 0) {
                Text('还没有收藏的媒体。')
                  .fontSize(13)
                  .fontColor(HiddenTheme.textSecondary)
                  .padding(20)
              } else {
                List({ space: 8 }) {
                  ForEach(this.favorites, (item: MediaItem) => {
                    ListItem() {
                      this.itemRow(item)
                    }
                  }, (item: MediaItem) => mediaItemKey(item))
                }
                .layoutWeight(1)
                .width('100%')
                .padding({ left: 16, right: 16, bottom: 12 })
                .scrollBar(BarState.Off)
              }
            } else {
              Row() {
                Text('播放历史与进度只保存在本扩展的独立存储中')
                  .fontSize(12)
                  .fontColor(HiddenTheme.textSecondary)
                Blank()
                Text('清空')
                  .fontSize(12)
                  .fontColor(HiddenTheme.danger)
                  .onClick(async () => {
                    await this.store.clearHistory();
                    this.reload();
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 16, bottom: 6 })

              if (this.history.length === 0) {
                Text('暂无播放历史。')
                  .fontSize(13)
                  .fontColor(HiddenTheme.textSecondary)
                  .padding(20)
              } else {
                List({ space: 8 }) {
                  ForEach(this.history, (entry: HistoryEntry) => {
                    ListItem() {
                      this.itemRow(entry.item)
                    }
                  }, (entry: HistoryEntry) => mediaItemKey(entry.item))
                }
                .layoutWeight(1)
                .width('100%')
                .padding({ left: 16, right: 16, bottom: 12 })
                .scrollBar(BarState.Off)
              }
            }
          }
        }
        .width('100%')
        .height('100%')
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HiddenTheme.bgTop)
  }
}
