import { safeToast, safeAlert, safeActionSheet } from '../components/HdUi';
import { HiddenRadius } from '../components/HiddenMediaWidgets';
import { HiddenTheme } from '../components/HiddenMediaWidgets';
import { HdIcon, HD_ICON_BACK } from '../components/HdIcon';
import {
  MediaItem,
  MediaSourceConfig,
  MediaSourceKind,
} from '../model/Models';
import { HiddenMediaStore } from '../store/HiddenMediaStore';
import {
  MediaSourceRegistry,
  SourceCheckResult,
  registerBuiltinMediaSources,
} from '../source/MediaSourceRegistry';

/**
 * Media source management page: add / edit / delete / enable / disable / check availability /
 * parse user-authorized addresses into library items. No site-specific logic lives here.
 */
@Component
export struct HiddenSourcesPage {
  onBack: () => void = () => {
  };
  onItemsAdded: (count: number) => void = () => {
  };
  private store: HiddenMediaStore = HiddenMediaStore.get();
  @State sources: MediaSourceConfig[] = [];
  @State editingId: string = '';
  @State name: string = '';
  @State kind: string = MediaSourceKind.DIRECT;
  @State baseUrl: string = '';
  @State category: string = '';
  @State note: string = '';
  @State parseInput: string = '';
  @State checking: boolean = false;
  @State statusText: string = '';
  @State kinds: string[] = [];

  aboutToAppear(): void {
    registerBuiltinMediaSources();
    this.kinds = MediaSourceRegistry.kinds();
    this.reload();
  }

  private reload(): void {
    this.sources = this.store.listSources();
  }

  private kindLabel(kind: string): string {
    if (kind === MediaSourceKind.DIRECT) {
      return '直链地址';
    }
    if (kind === MediaSourceKind.M3U8) {
      return 'HLS (m3u8)';
    }
    if (kind === MediaSourceKind.LOCAL) {
      return '本地文件';
    }
    if (kind === MediaSourceKind.MPD) {
      return 'DASH (mpd)';
    }
    return '自定义 (<' + kind + '>)';
  }

  private resetForm(): void {
    this.editingId = '';
    this.name = '';
    this.kind = MediaSourceKind.DIRECT;
    this.baseUrl = '';
    this.category = '';
    this.note = '';
    this.parseInput = '';
  }

  private beginEdit(source: MediaSourceConfig): void {
    this.editingId = source.id;
    this.name = source.name;
    this.kind = source.kind;
    this.baseUrl = source.baseUrl;
    this.category = source.category;
    this.note = source.note;
    this.parseInput = '';
  }

  private async save(): Promise<void> {
    if (this.name.trim().length === 0) {
      safeToast(this.getUIContext(), '请填写媒体源名称');
      return;
    }
    if (this.baseUrl.trim().length === 0 && this.parseInput.trim().length === 0) {
      safeToast(this.getUIContext(), '请填写媒体源地址或用例地址');
      return;
    }
    const config: MediaSourceConfig = {
      id: this.editingId,
      name: this.name,
      kind: this.kind,
      baseUrl: this.baseUrl,
      enabled: true,
      category: this.category,
      headers: {},
      note: this.note,
    };
    if (this.editingId.length === 0) {
      await this.store.addSource(config);
      safeToast(this.getUIContext(), '已添加媒体源');
    } else {
      await this.store.updateSource(this.editingId, config);
      safeToast(this.getUIContext(), '已更新媒体源');
    }
    this.resetForm();
    this.reload();
  }

  private async remove(source: MediaSourceConfig): Promise<void> {
    safeAlert(this.getUIContext(), {
      title: '删除媒体源',
      message: '确定删除「' + source.name + '」？已加入媒体库的条目会保留。',
      primaryButton: {
        value: '取消',
        action: () => {
        },
      },
      secondaryButton: {
        value: '删除',
        fontColor: HiddenTheme.danger,
        action: async () => {
          await this.store.removeSource(source.id);
          if (this.editingId === source.id) {
            this.resetForm();
          }
          this.reload();
        },
      },
    });
  }

  private async toggle(source: MediaSourceConfig): Promise<void> {
    await this.store.setSourceEnabled(source.id, !source.enabled);
    this.reload();
  }

  private async checkAll(): Promise<void> {
    this.checking = true;
    this.statusText = '正在检查媒体源可用性…';
    try {
      const results = await MediaSourceRegistry.checkAll(this.sources);
      const okCount = results.filter((r: SourceCheckResult) => r.ok).length;
      const failed = results.filter((r: SourceCheckResult) => !r.ok)
        .map((r: SourceCheckResult) => {
          const src = this.sources.find((s: MediaSourceConfig) => s.id === r.sourceId);
          return (src !== undefined ? src.name : r.sourceId) + ': ' + r.message;
        });
      this.statusText = '可用 ' + okCount + ' / ' + this.sources.length +
        (failed.length > 0 ? '；不可用：' + failed.join('，') : '');
    } finally {
      this.checking = false;
    }
  }

  private async parseToLibrary(source: MediaSourceConfig): Promise<void> {
    const input = this.parseInput.trim().length > 0 ? this.parseInput : source.baseUrl;
    const items: MediaItem[] = await MediaSourceRegistry.parse(source.kind, input, source);
    if (items.length === 0) {
      safeToast(this.getUIContext(), '未解析出可播放条目，请检查地址格式与状态码');
      return;
    }
    const added = await this.store.addItems(items);
    this.onItemsAdded(added);
    this.parseInput = '';
    safeToast(this.getUIContext(), '解析到 ' + items.length + ' 条，新增 ' + added + ' 条到媒体库');
  }

  build() {
    Column() {
      Row() {
        Row() {
          HdIcon({ name: HD_ICON_BACK, iconSize: 18, color: HiddenTheme.textPrimary })
        }
        .width(36)
        .height(36)
        .borderRadius(HiddenRadius.circle)
        .backgroundColor(HiddenTheme.card)
        .justifyContent(FlexAlign.Center)
        .onClick(() => this.onBack())
        Text('媒体源管理')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(HiddenTheme.textPrimary)
          .margin({ left: 8 })
        Blank()
        Button(this.checking ? '检查中…' : '检查可用性')
          .fontSize(13)
          .height(32)
          .backgroundColor(HiddenTheme.accentStrong)
          .enabled(!this.checking && this.sources.length > 0)
          .onClick(() => {
            this.checkAll();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      if (this.statusText.length > 0) {
        Text(this.statusText)
          .fontSize(12)
          .fontColor(HiddenTheme.textSecondary)
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 8 })
      }

      Scroll() {
        Column({ space: 10 }) {
          Text(this.editingId.length === 0 ? '添加媒体源' : '编辑媒体源')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(HiddenTheme.textPrimary)
            .width('100%')
          TextInput({ placeholder: '名称（例如：我的本地收藏）', text: this.name })
            .onChange((value: string) => {
              this.name = value;
            })
          Text('类型')
            .fontSize(12)
            .fontColor(HiddenTheme.textSecondary)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.kinds, (kind: string) => {
              Text(this.kindLabel(kind))
                .fontSize(12)
                .fontColor(this.kind === kind ? Color.White : HiddenTheme.textSecondary)
                .backgroundColor(this.kind === kind ? HiddenTheme.accentStrong : HiddenTheme.card)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .borderRadius(HiddenRadius.medium)
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.kind = kind;
                })
            }, (kind: string) => kind)
          }
          TextInput({ placeholder: '主地址（本地路径 / 授权在线地址 / 播放列表地址）', text: this.baseUrl })
            .onChange((value: string) => {
              this.baseUrl = value;
            })
          TextInput({ placeholder: '分类（可选）', text: this.category })
            .onChange((value: string) => {
              this.category = value;
            })
          TextInput({ placeholder: '备注（可选）', text: this.note })
            .onChange((value: string) => {
              this.note = value;
            })
          TextArea({ placeholder: '解析输入（可选）：每行一个用户有权访问的地址，支持 “标题|地址”', text: this.parseInput })
            .height(88)
            .onChange((value: string) => {
              this.parseInput = value;
            })
          Row({ space: 10 }) {
            Button(this.editingId.length === 0 ? '添加' : '保存修改')
              .fontSize(14)
              .layoutWeight(1)
              .backgroundColor(HiddenTheme.accentStrong)
              .onClick(() => {
                this.save();
              })
            if (this.editingId.length > 0) {
              Button('取消')
                .fontSize(14)
                .backgroundColor(HiddenTheme.card)
                .fontColor(HiddenTheme.textPrimary)
                .onClick(() => this.resetForm())
            }
          }
          .width('100%')

          Divider().color(HiddenTheme.cardBorder).margin({ top: 6, bottom: 6 })

          Text('已有媒体源（' + this.sources.length + '）')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(HiddenTheme.textPrimary)
            .width('100%')

          if (this.sources.length === 0) {
            Text('还没有媒体源。添加后即可解析并加入本地媒体库。\n播放器仅播放本地文件或你合法授权访问的地址，不提供任何抓取/绕过能力。')
              .fontSize(13)
              .fontColor(HiddenTheme.textSecondary)
              .width('100%')
          }

          ForEach(this.sources, (source: MediaSourceConfig) => {
            Column({ space: 6 }) {
              Row() {
                Column() {
                  Text(source.name)
                    .fontSize(15)
                    .fontColor(HiddenTheme.textPrimary)
                  Text(this.kindLabel(source.kind) + ' · ' + source.category)
                    .fontSize(12)
                    .fontColor(HiddenTheme.textSecondary)
                    .margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Toggle({ type: ToggleType.Switch, isOn: source.enabled })
                  .onChange((isOn: boolean) => {
                    if (isOn !== source.enabled) {
                      this.toggle(source);
                    }
                  })
              }
              .width('100%')

              Text(source.baseUrl)
                .fontSize(12)
                .fontColor(HiddenTheme.textSecondary)
                .width('100%')
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              if (source.note.length > 0) {
                Text(source.note)
                  .fontSize(12)
                  .fontColor(HiddenTheme.textSecondary)
                  .width('100%')
              }

              Row({ space: 8 }) {
                Button('解析入库')
                  .fontSize(12)
                  .height(30)
                  .backgroundColor(HiddenTheme.accentStrong)
                  .onClick(() => {
                    this.parseToLibrary(source);
                  })
                Button('编辑')
                  .fontSize(12)
                  .height(30)
                  .backgroundColor(HiddenTheme.card)
                  .fontColor(HiddenTheme.textPrimary)
                  .onClick(() => this.beginEdit(source))
                Button('删除')
                  .fontSize(12)
                  .height(30)
                  .backgroundColor('#33FF6B6B')
                  .fontColor(HiddenTheme.danger)
                  .onClick(() => {
                    this.remove(source);
                  })
              }
            }
            .padding(12)
            .borderRadius(HiddenRadius.medium)
            .backgroundColor(HiddenTheme.card)
            .border({ width: 1, color: HiddenTheme.cardBorder })
          }, (source: MediaSourceConfig) => source.id + '_' + source.enabled)
        }
        .padding({ left: 16, right: 16, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HiddenTheme.bgTop)
  }
}
