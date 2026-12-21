import { promptAction } from '@kit.ArkUI';
import { Radius } from '../common/Radius';
import { webview } from '@kit.ArkWeb';
import { AuthService } from '../services/AuthService';
import { Theme } from '../components/Glass';
import { BackAction } from '../components/Icon';

/**
 * 登录页：WebView + PKCE（与上游一致，网页授权走系统 WebView），
 * 另提供 Refresh Token 登录作为网页授权不可用时的备选。
 */
@Component
export struct LoginPage {
  onBack: () => void = () => {
  };
  @State url: string = '';
  @State status: string = '正在打开 pixiv 授权页…';
  @State exchanging: boolean = false;
  @State refreshTokenInput: string = '';
  @State showTokenLogin: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();
  private handled: boolean = false;

  aboutToAppear(): void {
    try {
      this.url = AuthService.beginLogin();
    } catch (e) {
      this.status = '无法生成登录地址，请改用 Refresh Token 登录';
      this.showTokenLogin = true;
    }
  }

  private async handleCallback(url: string): Promise<void> {
    if (this.handled) {
      return;
    }
    const code = AuthService.extractCode(url);
    if (code.length === 0) {
      return;
    }
    this.handled = true;
    this.exchanging = true;
    this.status = '已获取授权码，正在换取令牌…';
    const ok = await AuthService.exchangeCode(code);
    this.exchanging = false;
    if (ok) {
      promptAction.showToast({ message: '登录成功' });
      this.onBack();
    } else {
      this.handled = false;
      this.status = '换取令牌失败，请重试或改用 Refresh Token 登录';
      promptAction.showToast({ message: '登录失败' });
    }
  }

  private async loginWithToken(): Promise<void> {
    const token = this.refreshTokenInput.trim();
    if (token.length === 0) {
      promptAction.showToast({ message: '请输入 Refresh Token' });
      return;
    }
    this.exchanging = true;
    this.status = '正在使用 Refresh Token 登录…';
    const ok = await AuthService.loginWithRefreshToken(token);
    this.exchanging = false;
    if (ok) {
      this.refreshTokenInput = '';
      promptAction.showToast({ message: '登录成功' });
      this.onBack();
    } else {
      this.status = 'Refresh Token 登录失败，请检查令牌是否有效';
    }
  }

  build() {
    Column() {
      Row() {
        BackAction({
          onTap: () => {
            this.onBack();
          },
        })
        Text('登录 pixiv')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.textPrimary)
          .margin({ left: 8 })
        Blank()
        Text(this.showTokenLogin ? '网页授权' : '用 Token 登录')
          .fontSize(13)
          .fontColor(Theme.accent)
          .onClick(() => {
            this.showTokenLogin = !this.showTokenLogin;
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Text(this.status)
        .fontSize(12)
        .fontColor(Theme.textSecondary)
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 8 })

      if (this.showTokenLogin) {
        Column({ space: 12 }) {
          Text('使用 Refresh Token 登录')
            .fontSize(15)
            .fontColor(Theme.textPrimary)
          Text('仅使用你自己的令牌，切勿分享给他人。令牌通过系统 Asset Store 加密保存，不会写入日志。')
            .fontSize(12)
            .fontColor(Theme.textSecondary)
          TextInput({ placeholder: '粘贴 Refresh Token', text: this.refreshTokenInput })
            .type(InputType.Password)
            .onChange((value: string) => {
              this.refreshTokenInput = value;
            })
          Button(this.exchanging ? '登录中…' : '登录')
            .fontSize(14)
            .width('100%')
            .backgroundColor(Theme.accentStrong)
            .enabled(!this.exchanging)
            .onClick(() => {
              this.loginWithToken();
            })
        }
        .padding(16)
        .margin({ left: 16, right: 16 })
        .borderRadius(Radius.medium)
        .backgroundColor(Theme.glass)
        .border({ width: 1, color: Theme.glassBorder })
      } else {
        if (this.url.length > 0) {
          Web({ src: this.url, controller: this.controller })
            .width('100%')
            .layoutWeight(1)
            .javaScriptAccess(true)
            .domStorageAccess(true)
            .onPageBegin((event) => {
              const current = event !== undefined && event !== null ? event.url : '';
              if (current.length > 0 && (current.startsWith('pixiv://') || current.indexOf('auth/pixiv/callback') >= 0)) {
                this.handleCallback(current);
              }
            })
            .onErrorReceive((event) => {
              if (event !== undefined && event !== null) {
                this.status = '登录页加载失败：' + event.error.getErrorInfo() + '（可重试或改用 Refresh Token 登录）';
              }
            })
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bgTop)
  }
}
