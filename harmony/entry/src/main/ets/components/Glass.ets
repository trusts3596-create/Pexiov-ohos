import { image } from '@kit.ImageKit';
import { ImageLoader } from '../common/ImageLoader';
import { Illust } from '../common/Types';

/** Pexiov HarmonyOS visual tokens (liquid glass direction: translucent cards, soft borders, blur). */
export class Theme {
  static readonly bgTop: string = '#0B0E15';
  static readonly bgBottom: string = '#131824';
  static readonly glass: string = '#1FFFFFFF';
  static readonly glassStrong: string = '#33FFFFFF';
  static readonly glassBorder: string = '#2AFFFFFF';
  static readonly accent: string = '#8AB4FF';
  static readonly accentStrong: string = '#5B8DEF';
  static readonly accent2: string = '#FF8FB1';
  static readonly textPrimary: string = '#F5F7FA';
  static readonly textSecondary: string = '#B4BDCC';
  static readonly textMuted: string = '#7D8798';
  static readonly danger: string = '#FF6B6B';
  static readonly success: string = '#5BE49B';
}

@Component
export struct GlassBackground {
  build() {
    Column()
      .width('100%')
      .height('100%')
      .linearGradient({
        angle: 160,
        colors: [[Theme.bgTop, 0.0], [Theme.bgBottom, 1.0]],
      })
  }
}

/** 作品卡片：等比封面 + 标题 + 收藏数 + 分级/多页角标。 */
@Component
export struct IllustCard {
  illust: Illust = {
    rank: 0,
    id: 0,
    title: '',
    userName: '',
    userId: 0,
    tags: [],
    width: 0,
    height: 0,
    viewCount: 0,
    thumbUrl: '',
    bookmarkCount: 0,
    type: 0,
    pageCount: 1,
    likeCount: 0,
    createDate: '',
    xRestrict: 0,
    aiType: 0,
    comment: '',
    seriesId: 0,
    seriesTitle: '',
    seriesOrder: 0,
    seriesPrevId: 0,
    seriesNextId: 0,
    typeLabel: '插画',
    coverUrl: '',
    masterUrl: '',
    ratingLabel: null,
    pageLabel: null,
    createDateLabel: '',
    isManga: false,
    isUgoira: false,
    pageUrls: [],
    tagTranslations: {},
  };
  onTap: (illust: Illust) => void = () => {
  };
  onLongPress: (illust: Illust) => void = () => {
  };
  @State pixelMap: image.PixelMap | undefined = undefined;

  aboutToAppear(): void {
    this.loadCover();
  }

  private loadCover(): void {
    const url = this.illust.coverUrl.length > 0 ? this.illust.coverUrl : this.illust.thumbUrl;
    ImageLoader.load(url).then((pm: image.PixelMap | undefined) => {
      if (pm !== undefined) {
        this.pixelMap = pm;
      }
    });
  }

  private coverRatio(): number {
    if (this.illust.width > 0 && this.illust.height > 0) {
      return Math.max(0.55, Math.min(1.6, this.illust.width / this.illust.height));
    }
    return 0.72;
  }

  private bookmarkLabel(): string {
    const n = this.illust.bookmarkCount;
    if (n >= 10000) {
      return (Math.floor(n / 1000) / 10).toFixed(1) + '万';
    }
    return '' + n;
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.pixelMap !== undefined) {
          Image(this.pixelMap)
            .width('100%')
            .aspectRatio(this.coverRatio())
            .objectFit(ImageFit.Cover)
            .borderRadius({ topLeft: 16, topRight: 16 })
        } else {
          Column() {
            Text(this.illust.typeLabel)
              .fontSize(12)
              .fontColor(Theme.textMuted)
          }
          .width('100%')
          .aspectRatio(this.coverRatio())
          .justifyContent(FlexAlign.Center)
          .borderRadius({ topLeft: 16, topRight: 16 })
          .backgroundColor('#1A2233')
        }

        Row({ space: 4 }) {
          if (this.illust.ratingLabel !== null) {
            Text(this.illust.ratingLabel)
              .fontSize(9)
              .fontColor(Color.White)
              .backgroundColor('#CCFF5C7A')
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(6)
          }
          if (this.illust.pageLabel !== null) {
            Text(this.illust.pageLabel)
              .fontSize(9)
              .fontColor(Color.White)
              .backgroundColor('#99000000')
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(6)
          }
          if (this.illust.aiType === 2) {
            Text('AI')
              .fontSize(9)
              .fontColor(Color.White)
              .backgroundColor('#99B07CFF')
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(6)
          }
        }
        .padding(6)

        if (this.illust.isUgoira) {
          Text('▶')
            .fontSize(20)
            .fontColor('#CCFFFFFF')
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: 56 })
        }
      }
      .width('100%')

      Column({ space: 2 }) {
        Text(this.illust.title)
          .fontSize(13)
          .fontColor(Theme.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Row() {
          Text(this.illust.userName)
            .fontSize(11)
            .fontColor(Theme.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text('♥ ' + this.bookmarkLabel())
            .fontSize(11)
            .fontColor(Theme.accent2)
        }
        .width('100%')
      }
      .padding({ left: 8, right: 8, top: 6, bottom: 8 })
      .width('100%')
    }
    .width('100%')
    .backgroundColor(Theme.glass)
    .borderRadius(16)
    .border({ width: 1, color: Theme.glassBorder })
    .clip(true)
    .onClick(() => {
      this.onTap(this.illust);
    })
    .gesture(
      LongPressGesture({ repeat: false })
        .onAction(() => {
          this.onLongPress(this.illust);
        }),
    )
  }
}

/** 等高网格（按 columns 分行，保持稳定布局与滚动性能）。 */
@Component
export struct IllustGrid {
  items: Illust[] = [];
  columns: number = 2;
  onTap: (illust: Illust) => void = () => {
  };
  onLongPress: (illust: Illust) => void = () => {
  };

  private rows(): Illust[][] {
    const cols = Math.max(1, this.columns);
    const out: Illust[][] = [];
    let i = 0;
    while (i < this.items.length) {
      out.push(this.items.slice(i, i + cols));
      i += cols;
    }
    return out;
  }

  private placeholders(count: number): number[] {
    const out: number[] = [];
    for (let i = 0; i < count; i++) {
      out.push(i);
    }
    return out;
  }

  build() {
    Column({ space: 8 }) {
      ForEach(this.rows(), (row: Illust[], rowIndex: number) => {
        Row({ space: 8 }) {
          ForEach(row, (item: Illust) => {
            Column() {
              IllustCard({
                illust: item,
                onTap: this.onTap,
                onLongPress: this.onLongPress,
              })
            }
            .layoutWeight(1)
          }, (item: Illust) => '' + item.id + '_' + item.rank)
          ForEach(this.placeholders(Math.max(1, this.columns) - row.length), (idx: number) => {
            Column().layoutWeight(1)
          }, (idx: number) => 'placeholder_' + rowIndex + '_' + idx)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (row: Illust[], rowIndex: number) => 'row_' + rowIndex + '_' + (row.length > 0 ? row[0].id : 0) + '_' + row.length)
    }
    .width('100%')
  }
}

/** 空态 / 加载 / 错误提示条。 */
@Component
export struct StatusHint {
  text: string = '';
  loading: boolean = false;
  onRetry: () => void = () => {
  };

  build() {
    Column({ space: 8 }) {
      if (this.loading) {
        LoadingProgress()
          .width(28)
          .height(28)
          .color(Theme.accent)
      }
      Text(this.text)
        .fontSize(13)
        .fontColor(Theme.textSecondary)
        .textAlign(TextAlign.Center)
        .lineHeight(20)
      if (!this.loading && this.text.length > 0) {
        Button('重试')
          .fontSize(12)
          .height(30)
          .backgroundColor(Theme.glassStrong)
          .fontColor(Theme.textPrimary)
          .onClick(() => this.onRetry())
      }
    }
    .width('100%')
    .padding({ top: 28, bottom: 28, left: 24, right: 24 })
  }
}
