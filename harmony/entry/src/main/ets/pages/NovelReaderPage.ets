import { promptAction } from '@kit.ArkUI';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { AppState } from '../common/AppState';
import { emptyNovel } from '../common/Defaults';
import { Novel } from '../common/Types';
import { PixivService } from '../services/PixivService';
import { Theme } from '../components/Glass';
import { BackAction, Icon, ICON_DOWNLOAD } from '../components/Icon';

/** 小说阅读页：详情加载、字号调节、段落阅读、进度保存与续读。 */
@Component
export struct NovelReaderPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  seed: Novel = emptyNovel();
  onBack: () => void = () => {
  };
  @State novel: Novel = emptyNovel();
  @State paragraphs: string[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State fontSize: number = 17;
  @State lineHeight: number = 30;
  @State currentIndex: number = 0;
  @State savedIndex: number = 0;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.novel = this.seed;
    this.savedIndex = AppState.get().novelPos(this.seed.id);
    this.currentIndex = this.savedIndex;
    this.load();
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      const detail = await PixivService.novelDetail(this.novel.id);
      if (detail !== undefined) {
        this.novel = detail;
        this.paragraphs = detail.content.split('\n').map((line: string) => line.trim()).filter((line: string) => line.length > 0);
        if (this.savedIndex > 0 && this.savedIndex < this.paragraphs.length) {
          setTimeout(() => {
            try {
              this.scroller.scrollToIndex(this.savedIndex);
            } catch (e) {
            }
          }, 300);
        }
      } else {
        this.error = PixivService.lastError.length > 0 ? PixivService.lastError : '无法加载小说正文';
      }
    } finally {
      this.loading = false;
    }
  }

  private async saveProgress(): Promise<void> {
    await AppState.get().saveNovelProgress(this.novel.id, this.currentIndex);
    this.savedIndex = this.currentIndex;
  }

  /** Export the novel as a TXT file through the system document picker (no storage permission needed). */
  private async exportTxt(): Promise<void> {
    if (this.novel.content.length === 0) {
      promptAction.showToast({ message: '正文还没加载好' });
      return;
    }
    const lines: string[] = [this.novel.title, this.novel.userName];
    if (this.novel.seriesTitle.length > 0) {
      lines.push('系列：' + this.novel.seriesTitle);
    }
    lines.push('PID ' + this.novel.id);
    const text = lines.join('\n') + '\n\n' + this.novel.content;
    const fileName = 'pixiv_novel_' + this.novel.id + '.txt';
    try {
      const options = new picker.DocumentSaveOptions();
      options.newFileNames = [fileName];
      const viewPicker = new picker.DocumentViewPicker();
      const uris = await viewPicker.save(options);
      if (uris === undefined || uris.length === 0) {
        return;
      }
      const file = fs.openSync(uris[0], fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, text);
      } finally {
        fs.closeSync(file);
      }
      promptAction.showToast({ message: '已导出 ' + fileName });
    } catch (e) {
      promptAction.showToast({ message: '导出失败：' + JSON.stringify(e) });
    }
  }

  build() {
    Column() {
      Row() {
        BackAction({
          onTap: () => {
            this.saveProgress();
            this.onBack();
          },
        })
        Blank()
        Text('A-')
          .fontSize(14)
          .fontColor(Theme.accent)
          .padding({ left: 8, right: 8 })
          .onClick(() => {
            this.fontSize = Math.max(13, this.fontSize - 1);
            this.lineHeight = this.fontSize + 13;
          })
        Text('A+')
          .fontSize(14)
          .fontColor(Theme.accent)
          .padding({ left: 8, right: 8 })
          .onClick(() => {
            this.fontSize = Math.min(26, this.fontSize + 1);
            this.lineHeight = this.fontSize + 13;
          })
        Text('续读')
          .fontSize(13)
          .fontColor(Theme.accent)
          .padding({ left: 8 })
          .onClick(() => {
            if (this.savedIndex > 0 && this.savedIndex < this.paragraphs.length) {
              try {
                this.scroller.scrollToIndex(this.savedIndex);
              } catch (e) {
              }
              promptAction.showToast({ message: '已跳转到上次阅读位置（第 ' + (this.savedIndex + 1) + ' 段）' });
            } else {
              promptAction.showToast({ message: '暂无阅读进度' });
            }
          })
        Row({ space: 3 }) {
          Icon({ name: ICON_DOWNLOAD, iconSize: 14, color: Theme.accent })
          Text('导出TXT')
            .fontSize(13)
            .fontColor(Theme.accent)
        }
        .padding({ left: 8, top: 6, bottom: 6 })
        .onClick(() => {
          this.exportTxt();
        })
      }
      .width('100%')
      .padding({ left: 16, right: 12, top: 12, bottom: 6 })

      if (this.loading) {
        Column({ space: 10 }) {
          LoadingProgress().width(30).height(30).color(Theme.accent)
          Text('正在加载小说…').fontSize(12).fontColor(Theme.textSecondary)
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.error.length > 0) {
        Column({ space: 10 }) {
          Text(this.error).fontSize(13).fontColor(Theme.textSecondary)
          Button('重试')
            .fontSize(13)
            .backgroundColor(Theme.accentStrong)
            .onClick(() => {
              this.load();
            })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Column({ space: 6 }) {
          Text(this.novel.title)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.textPrimary)
            .width('100%')
          Text(this.novel.userName + ' · ' + this.novel.charLabel + ' · 约 ' + this.novel.readMinutes + ' 分钟')
            .fontSize(12)
            .fontColor(Theme.textSecondary)
            .width('100%')
          if (this.novel.tags.length > 0) {
            Text(this.novel.tags.map((t: string) => '#' + t).join('  '))
              .fontSize(11)
              .fontColor(Theme.accent)
              .width('100%')
          }
        }
        .padding({ left: 16, right: 16, bottom: 8 })

        List({ scroller: this.scroller }) {
          ForEach(this.paragraphs, (paragraph: string, index: number) => {
            ListItem() {
              Text(paragraph)
                .fontSize(this.fontSize)
                .lineHeight(this.lineHeight)
                .fontColor(Theme.textPrimary)
                .width('100%')
                .padding({ left: 16, right: 16, top: 6, bottom: 6 })
            }
          }, (paragraph: string, index: number) => index + '_' + paragraph.length)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentEndOffset(this.bottomIndicatorHeight + 24)
        .onScrollIndex((start: number) => {
          this.currentIndex = start;
        })
        .onReachEnd(() => {
          this.saveProgress();
        })

        Row() {
          Text('进度：第 ' + (this.currentIndex + 1) + ' / ' + this.paragraphs.length + ' 段')
            .fontSize(11)
            .fontColor(Theme.textMuted)
          Blank()
          Text('保存进度')
            .fontSize(12)
            .fontColor(Theme.accent)
            .onClick(() => {
              this.saveProgress();
              promptAction.showToast({ message: '已保存阅读进度' });
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 6, bottom: 10 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.readerBg)
  }
}
