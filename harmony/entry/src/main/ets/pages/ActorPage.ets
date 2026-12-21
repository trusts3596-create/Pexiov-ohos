import { promptAction } from '@kit.ArkUI';
import { Radius } from '../common/Radius';
import { image } from '@kit.ImageKit';
import { AppState } from '../common/AppState';
import { Illust, UserProfile } from '../common/Types';
import { Route } from '../common/Router';
import { PixivService } from '../services/PixivService';
import { AuthService } from '../services/AuthService';
import { ImageLoader } from '../common/ImageLoader';
import { GlassBackground, IllustGrid, StatusHint, Theme } from '../components/Glass';
import { BackAction } from '../components/Icon';

/** 画师主页：资料、关注/取关（需登录）、公开作品列表。 */
@Component
export struct ActorPage {
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  userId: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  onBack: () => void = () => {
  };
  @State profile: UserProfile | undefined = undefined;
  @State works: Illust[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State avatar: image.PixelMap | undefined = undefined;
  @State followed: boolean = false;
  @State followBusy: boolean = false;
  @State loggedIn: boolean = false;

  aboutToAppear(): void {
    this.loggedIn = AuthService.loggedIn;
    this.load();
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      const p = await PixivService.userInfo(this.userId);
      if (p !== undefined) {
        this.profile = p;
        this.followed = p.isFollowed;
        if (p.avatarUrl.length > 0) {
          ImageLoader.load(p.avatarUrl).then((pm: image.PixelMap | undefined) => {
            if (pm !== undefined) {
              this.avatar = pm;
            }
          });
        }
      } else if (PixivService.lastError.length > 0) {
        this.error = PixivService.lastError;
      }
      this.works = await PixivService.userWorks(this.userId);
      if (this.loggedIn) {
        const remote = await PixivService.followDetail(this.userId);
        if (remote !== undefined) {
          this.followed = remote;
        }
      }
    } finally {
      this.loading = false;
    }
  }

  private async toggleFollow(): Promise<void> {
    if (!AuthService.loggedIn) {
      promptAction.showToast({ message: '请先登录后再关注' });
      return;
    }
    this.followBusy = true;
    const target = !this.followed;
    const ok = await PixivService.setFollow(this.userId, target);
    this.followBusy = false;
    if (ok) {
      this.followed = target;
      promptAction.showToast({ message: target ? '已关注' : '已取消关注' });
    } else {
      promptAction.showToast({ message: '操作失败：' + PixivService.lastError });
    }
  }

  build() {
    Stack() {
      GlassBackground()
      Column() {
        Row() {
          BackAction({
            onTap: () => {
              this.onBack();
            },
          })
          Blank()
          Text('画师主页')
            .fontSize(15)
            .fontColor(Theme.textSecondary)
        }
        .width('100%')
        .padding({ left: 12, right: 16, top: 8, bottom: 4 })

        if (this.loading && this.profile === undefined) {
          StatusHint({ text: '正在加载画师资料…', loading: true })
        } else if (this.profile === undefined) {
          StatusHint({
            text: this.error.length > 0 ? this.error : '无法读取画师资料',
            loading: false,
            onRetry: () => {
              this.load();
            },
          })
        } else {
          Scroll() {
            Column({ space: 12 }) {
              Row({ space: 12 }) {
                if (this.avatar !== undefined) {
                  Image(this.avatar).width(64).height(64).borderRadius(Radius.circle).objectFit(ImageFit.Cover)
                } else {
                  Column() { Text('画').fontSize(16).fontColor(Theme.textSecondary) }
                    .width(64).height(64).borderRadius(Radius.circle).backgroundColor(Theme.glassStrong).justifyContent(FlexAlign.Center)
                }
                Column({ space: 4 }) {
                  Text(this.profile!.name)
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Theme.textPrimary)
                  Text('UID ' + this.profile!.userId + ' · 作品 ' + this.works.length)
                    .fontSize(12)
                    .fontColor(Theme.textSecondary)
                  if (this.profile!.comment.length > 0) {
                    Text(this.profile!.comment)
                      .fontSize(12)
                      .fontColor(Theme.textMuted)
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')

              Row({ space: 8 }) {
                Button(this.followBusy ? '处理中…' : (this.followed ? '已关注（点按取关）' : '关注'))
                  .fontSize(13)
                  .layoutWeight(1)
                  .backgroundColor(this.followed ? Theme.glassStrong : Theme.accentStrong)
                  .fontColor(this.followed ? Theme.textPrimary : Color.White)
                  .enabled(!this.followBusy)
                  .onClick(() => {
                    this.toggleFollow();
                  })
                Button(AppState.get().isMuted('user', '' + this.userId) ? '已屏蔽' : '屏蔽画师')
                  .fontSize(13)
                  .backgroundColor(Theme.glass)
                  .fontColor(Theme.textPrimary)
                  .onClick(async () => {
                    await AppState.get().toggleMute('user', '' + this.userId, this.profile!.name);
                    promptAction.showToast({ message: '已更新屏蔽设置' });
                  })
              }
              .width('100%')

              if (this.works.length === 0) {
                Text('没有可显示的公开作品（部分作品可能被内容过滤或屏蔽规则隐藏）')
                  .fontSize(12)
                  .fontColor(Theme.textMuted)
                  .width('100%')
              } else {
                IllustGrid({
                  items: this.works,
                  columns: AppState.get().columns,
                  onTap: (illust: Illust) => {
                    this.onOpen(new Route('detail', illust));
                  },
                })
              }
            }
            .padding({ left: 16, right: 16, bottom: 24 + this.bottomIndicatorHeight })
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
