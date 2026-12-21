import { promptAction } from '@kit.ArkUI';
import { Radius } from '../common/Radius';
import { AppState } from '../common/AppState';
import { Route, ROUTE_HIDDEN } from '../common/Router';
import { AuthService } from '../services/AuthService';
import { postJson } from '../common/Http';
import { core, parseEngineInfo, sharedCoreVersion } from '../common/Bridge';
import { TranslationEngineInfo, MuteEntryJson } from '../common/Types';
import { Theme } from '../components/Glass';
import { BackAction, Icon, ICON_FORWARD } from '../components/Icon';
import { HiddenMediaStore } from 'hidden_media';

const VERSION_TAPS_TO_UNLOCK: number = 7;

/** 设置页：内容过滤、外观、下载、AI 翻译、隐藏媒体入口（版本号连点 7 次解锁）、关于。 */
@Component
export struct SettingsPage {
  onOpen: (route: Route) => void = () => {
  };
  onBack: () => void = () => {
  };
  private state: AppState = AppState.get();

  @State r18: boolean = false;
  @State r18g: boolean = false;
  @State showAi: boolean = true;
  @State columns: number = 2;
  @State theme: string = 'dark';
  @State downloadRenamed: boolean = true;
  @State downloadByType: boolean = true;

  @State aiEnabled: boolean = false;
  @State aiEndpoint: string = '';
  @State aiModel: string = '';
  @State aiKey: string = '';
  @State aiTargetLang: string = '';
  @State aiNoThinking: boolean = true;
  @State aiOllama: boolean = false;
  @State aiRulesEnabled: boolean = false;
  @State aiRules: string = '';
  @State aiTesting: boolean = false;
  @State aiTestResult: string = '';

  @State hiddenUnlocked: boolean = false;
  @State hiddenEnabled: boolean = false;
  @State versionTaps: number = 0;
  @State coreVersion: string = '';
  @State muteList: MuteEntryJson[] = [];

  aboutToAppear(): void {
    this.syncFromState();
    this.coreVersion = sharedCoreVersion();
  }

  private syncFromState(): void {
    this.r18 = this.state.r18;
    this.r18g = this.state.r18g;
    this.showAi = this.state.showAi;
    this.columns = this.state.columns;
    this.theme = this.state.theme;
    this.downloadRenamed = this.state.downloadRenamed;
    this.downloadByType = this.state.downloadByType;
    this.aiEnabled = this.state.aiEnabled;
    this.aiEndpoint = this.state.aiEndpoint;
    this.aiModel = this.state.aiModel;
    this.aiKey = this.state.aiKey;
    this.aiTargetLang = this.state.aiTargetLang;
    this.aiNoThinking = this.state.aiNoThinking;
    this.aiOllama = this.state.aiOllama;
    this.aiRulesEnabled = this.state.aiRulesEnabled;
    this.aiRules = this.state.aiRules;
    this.hiddenUnlocked = HiddenMediaStore.get().isUnlocked();
    this.hiddenEnabled = HiddenMediaStore.get().isEnabled();
    this.muteList = this.state.mute.slice();
  }

  private muteKindLabel(kind: string): string {
    if (kind === 'user') {
      return '画师';
    }
    if (kind === 'tag') {
      return '标签';
    }
    if (kind === 'work') {
      return '作品';
    }
    if (kind === 'novel') {
      return '小说';
    }
    return kind;
  }

  private async liftMute(entry: MuteEntryJson): Promise<void> {
    await this.state.removeMute(entry.kind, entry.value);
    this.muteList = this.state.mute.slice();
    promptAction.showToast({ message: '已解除屏蔽' });
  }

  private async liftAllMute(): Promise<void> {
    await this.state.clearMute();
    this.muteList = this.state.mute.slice();
    promptAction.showToast({ message: '已清空全部屏蔽' });
  }

  private async applyContent(r18: boolean, r18g: boolean, showAi: boolean): Promise<void> {
    await this.state.updateContentSettings(r18, r18g, showAi);
    this.r18 = this.state.r18;
    this.r18g = this.state.r18g;
    this.showAi = this.state.showAi;
  }

  private async saveAi(): Promise<void> {
    await this.state.updateAiSettings(this.aiEnabled, this.aiEndpoint, this.aiModel, this.aiTargetLang, this.aiNoThinking, this.aiOllama, this.aiKey, this.aiRulesEnabled, this.aiRules);
    this.aiRules = this.state.aiRules;
    promptAction.showToast({ message: 'AI 翻译设置已保存' });
  }

  private async testAi(): Promise<void> {
    this.aiTesting = true;
    this.aiTestResult = '';
    try {
      const infoJson = core().translationEngineInfo(this.aiEndpoint, this.aiKey, this.aiModel, this.aiNoThinking, this.aiOllama);
      const info = parseEngineInfo(infoJson);
      const typedInfo: TranslationEngineInfo = info;
      if (!typedInfo.ready) {
        this.aiTestResult = '配置未就绪：请检查服务地址、模型名与 API Key';
        return;
      }
      const rules = this.aiRulesEnabled ? this.aiRules : '';
      const body = core().translationRequestBody(this.aiEndpoint, this.aiKey, this.aiModel, this.aiNoThinking, this.aiOllama, this.aiTargetLang, rules, 'こんにちは、世界。');
      const headers: Record<string, string> = {};
      if (this.aiKey.trim().length > 0) {
        headers['Authorization'] = 'Bearer ' + this.aiKey.trim();
      }
      const response = await postJson(typedInfo.chatUrl, headers, body, 30000);
      if (!response.ok) {
        this.aiTestResult = core().translationHttpError(response.status, response.body);
        return;
      }
      const content = core().translationContent(response.body, this.aiOllama);
      this.aiTestResult = content.startsWith('ERROR:') ? content.substring(6) : '成功：' + content;
    } catch (e) {
      this.aiTestResult = '测试失败：' + JSON.stringify(e);
    } finally {
      this.aiTesting = false;
    }
  }

  private async onVersionTap(): Promise<void> {
    if (this.hiddenUnlocked) {
      return;
    }
    this.versionTaps++;
    const remain = VERSION_TAPS_TO_UNLOCK - this.versionTaps;
    if (remain > 0) {
      if (remain <= 3) {
        promptAction.showToast({ message: '再点击 ' + remain + ' 次' });
      }
      return;
    }
    this.versionTaps = 0;
    await this.promptUnlockHidden();
  }

  private async promptUnlockHidden(): Promise<void> {
    AlertDialog.show({
      title: '隐藏媒体扩展',
      message: '这是一个独立的本地媒体库与播放器扩展：\n· 与 Pixiv 的收藏、历史、设置完全隔离；\n· 仅播放本地视频或你合法授权访问的在线地址，不提供抓取或绕过能力；\n· 需要在说明页明确启用后才会出现在「我的」中。\n是否解锁？（解锁后仍需手动启用）',
      primaryButton: {
        value: '取消',
        action: () => {
        },
      },
      secondaryButton: {
        value: '解锁并查看说明',
        action: async () => {
          await HiddenMediaStore.get().unlock();
          this.hiddenUnlocked = HiddenMediaStore.get().isUnlocked();
          this.hiddenEnabled = HiddenMediaStore.get().isEnabled();
          promptAction.showToast({ message: '已解锁隐藏媒体，请进入后阅读说明并手动启用' });
        },
      },
    });
  }

  private async cycleTheme(): Promise<void> {
    const order: string[] = ['dark', 'light', 'system'];
    const idx = order.indexOf(this.state.theme);
    const next = order[(idx + 1) % order.length];
    await this.state.setTheme(next);
    this.theme = this.state.theme;
    promptAction.showToast({ message: '主题：' + this.state.themeLabel() });
  }

  private async setHiddenEnabled(enabled: boolean): Promise<void> {
    await HiddenMediaStore.get().setEnabled(enabled);
    this.hiddenEnabled = HiddenMediaStore.get().isEnabled();
    promptAction.showToast({ message: enabled ? '已启用隐藏媒体扩展' : '已关闭隐藏媒体扩展（数据保留）' });
  }

  @Builder
  sectionTitle(title: string) {
    Text(title)
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor(Theme.accent)
      .width('100%')
      .margin({ top: 10, bottom: 4 })
  }

  @Builder
  switchRow(title: string, subtitle: string, value: boolean, enabled: boolean, onChange: (v: boolean) => void) {
    Row() {
      Column({ space: 2 }) {
        Text(title).fontSize(14).fontColor(Theme.textPrimary)
        if (subtitle.length > 0) {
          Text(subtitle).fontSize(11).fontColor(Theme.textMuted)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: value })
        .enabled(enabled)
        .onChange((isOn: boolean) => {
          onChange(isOn);
        })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .borderRadius(Radius.medium)
    .backgroundColor(Theme.glass)
    .border({ width: 1, color: Theme.glassBorder })
  }

  build() {
    Column() {
      Row() {
        BackAction({
          onTap: () => {
            this.onBack();
          },
        })
        Text('设置')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.textPrimary)
          .margin({ left: 8 })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 6 })

      Scroll() {
        Column({ space: 8 }) {
          this.sectionTitle('内容过滤')
          this.switchRow('显示 R-18 内容', '默认关闭；成人排行需登录并手动开启', this.r18, true, (v: boolean) => {
            this.applyContent(v, v ? this.r18g : false, this.showAi);
          })
          this.switchRow('显示 R-18G 内容', '开启 G 会自动开启 R-18；关闭 R-18 会自动关闭 G', this.r18g, this.r18, (v: boolean) => {
            this.applyContent(this.r18 || v, v, this.showAi);
          })
          this.switchRow('显示 AI 生成内容', '关闭后过滤 AI 标记作品', this.showAi, true, (v: boolean) => {
            this.applyContent(this.r18, this.r18g, v);
          })

          this.sectionTitle('外观')
          Row() {
            Text('作品列数').fontSize(14).fontColor(Theme.textPrimary)
            Blank()
            Text('−').fontSize(18).fontColor(Theme.accent).padding({ left: 12, right: 12 })
              .onClick(async () => {
                await this.state.updateAppearance(this.columns - 1, this.theme);
                this.columns = this.state.columns;
                promptAction.showToast({ message: '列数：' + this.columns + '（重新进入列表页生效）' });
              })
            Text('' + this.columns).fontSize(14).fontColor(Theme.textPrimary)
            Text('+').fontSize(18).fontColor(Theme.accent).padding({ left: 12, right: 12 })
              .onClick(async () => {
                await this.state.updateAppearance(this.columns + 1, this.theme);
                this.columns = this.state.columns;
                promptAction.showToast({ message: '列数：' + this.columns + '（重新进入列表页生效）' });
              })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .borderRadius(Radius.medium)
          .backgroundColor(Theme.glass)

          Row() {
            Column({ space: 2 }) {
              Text('主题').fontSize(14).fontColor(Theme.textPrimary)
              Text('点击切换：深色 → 浅色 → 跟随系统').fontSize(11).fontColor(Theme.textMuted)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Row({ space: 2 }) {
              Text(this.state.themeLabel()).fontSize(12).fontColor(Theme.accent)
              Icon({ name: ICON_FORWARD, iconSize: 14, color: Theme.accent })
            }
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .borderRadius(Radius.medium)
          .backgroundColor(Theme.glass)
          .border({ width: 1, color: Theme.glassBorder })
          .onClick(() => {
            this.cycleTheme();
          })

          this.sectionTitle('屏蔽管理')
          if (this.muteList.length === 0) {
            Text('暂无屏蔽条目。在作品详情长按标签、点击「屏蔽画师」或在画师主页屏蔽后会出现在这里。')
              .fontSize(12)
              .fontColor(Theme.textMuted)
              .width('100%')
          } else {
            ForEach(this.muteList, (entry: MuteEntryJson) => {
              Row({ space: 8 }) {
                Column({ space: 2 }) {
                  Text(this.muteKindLabel(entry.kind) + '：' + entry.label)
                    .fontSize(13)
                    .fontColor(Theme.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  Text(entry.kind + ':' + entry.value)
                    .fontSize(10)
                    .fontColor(Theme.textMuted)
                    .width('100%')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text('解除')
                  .fontSize(12)
                  .fontColor(Theme.accent)
                  .padding({ left: 10, right: 4, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.liftMute(entry);
                  })
              }
              .width('100%')
              .padding({ left: 14, right: 10, top: 8, bottom: 8 })
              .borderRadius(Radius.medium)
              .backgroundColor(Theme.glass)
              .border({ width: 1, color: Theme.glassBorder })
            }, (entry: MuteEntryJson) => entry.kind + ':' + entry.value)
            Button('全部解除')
              .fontSize(12)
              .width('100%')
              .backgroundColor(Theme.glass)
              .fontColor(Theme.danger)
              .onClick(() => {
                this.liftAllMute();
              })
          }

          this.sectionTitle('下载')
          this.switchRow('按「画师 - 标题 - id_p页」命名', '关闭时使用 pixiv_{id}_p{页} 命名', this.downloadRenamed, true, async (v: boolean) => {
            await this.state.updateDownloadSettings(v, this.downloadByType);
            this.downloadRenamed = this.state.downloadRenamed;
          })
          this.switchRow('按类型分目录（插画 / 漫画 / 动图）', '关闭后直接保存到 Pexiov 目录', this.downloadByType, true, async (v: boolean) => {
            await this.state.updateDownloadSettings(this.downloadRenamed, v);
            this.downloadByType = this.state.downloadByType;
          })

          this.sectionTitle('AI 翻译')
          this.switchRow('启用翻译', '翻译时原文会发送到你配置的服务', this.aiEnabled, true, (v: boolean) => {
            this.aiEnabled = v;
          })
          this.switchRow('Ollama 本地服务', '开启后按 Ollama /api/chat 协议请求', this.aiOllama, true, (v: boolean) => {
            this.aiOllama = v;
          })
          Column({ space: 8 }) {
            TextInput({ placeholder: '服务地址（OpenAI 兼容 chat/completions）', text: this.aiEndpoint })
              .onChange((value: string) => {
                this.aiEndpoint = value;
              })
            TextInput({ placeholder: '模型名', text: this.aiModel })
              .onChange((value: string) => {
                this.aiModel = value;
              })
            TextInput({ placeholder: 'API Key（加密保存到 Asset Store）', text: this.aiKey })
              .type(InputType.Password)
              .onChange((value: string) => {
                this.aiKey = value;
              })
            TextInput({ placeholder: '目标语言（默认 简体中文）', text: this.aiTargetLang })
              .onChange((value: string) => {
                this.aiTargetLang = value;
              })
            this.switchRow('关闭思考模式（no_thinking / think=false）', '', this.aiNoThinking, true, (v: boolean) => {
              this.aiNoThinking = v;
            })
            this.switchRow('启用附加翻译规则', '', this.aiRulesEnabled, true, (v: boolean) => {
              this.aiRulesEnabled = v;
            })
            TextArea({ placeholder: '翻译规则（prompt-inject / override 纯文本）', text: this.aiRules })
              .height(90)
              .onChange((value: string) => {
                this.aiRules = value;
              })
            Row({ space: 8 }) {
              Button('保存')
                .fontSize(13)
                .layoutWeight(1)
                .backgroundColor(Theme.accentStrong)
                .onClick(() => {
                  this.saveAi();
                })
              Button(this.aiTesting ? '测试中…' : '测试翻译')
                .fontSize(13)
                .layoutWeight(1)
                .backgroundColor(Theme.glassStrong)
                .fontColor(Theme.textPrimary)
                .enabled(!this.aiTesting)
                .onClick(() => {
                  this.testAi();
                })
            }
            .width('100%')
            if (this.aiTestResult.length > 0) {
              Text(this.aiTestResult)
                .fontSize(12)
                .fontColor(this.aiTestResult.startsWith('成功') ? Theme.success : Theme.danger)
                .width('100%')
            }
          }
          .padding(12)
          .borderRadius(Radius.medium)
          .backgroundColor(Theme.glass)
          .border({ width: 1, color: Theme.glassBorder })

          this.sectionTitle('隐藏媒体')
          if (this.hiddenUnlocked) {
            this.switchRow('启用隐藏媒体扩展', '独立媒体库 / AVPlayer 播放器 / 媒体源管理；数据与 Pixiv 隔离', this.hiddenEnabled, true, (v: boolean) => {
              this.setHiddenEnabled(v);
            })
            Button('进入隐藏媒体')
              .fontSize(13)
              .width('100%')
              .backgroundColor(Theme.accentStrong)
              .onClick(() => {
                this.onOpen(new Route(ROUTE_HIDDEN));
              })
            Button('关闭并保留数据')
              .fontSize(12)
              .width('100%')
              .backgroundColor(Theme.glass)
              .fontColor(Theme.textSecondary)
              .onClick(async () => {
                await HiddenMediaStore.get().disableAndReset();
                this.hiddenEnabled = false;
                promptAction.showToast({ message: '已关闭隐藏媒体扩展' });
              })
          } else {
            Text('隐藏入口：连续点击下方版本号 ' + VERSION_TAPS_TO_UNLOCK + ' 次（已点击 ' + this.versionTaps + ' 次）')
              .fontSize(12)
              .fontColor(Theme.textMuted)
              .width('100%')
          }

          this.sectionTitle('关于')
          Column({ space: 6 }) {
            Row() {
              Text('版本').fontSize(14).fontColor(Theme.textPrimary)
              Blank()
              Text('1.6.119（跟随上游 v1.6.119）').fontSize(12).fontColor(Theme.textSecondary)
            }
            .width('100%')
            .onClick(() => {
              this.onVersionTap();
            })
            Row() {
              Text('共享核心').fontSize(14).fontColor(Theme.textPrimary)
              Blank()
              Text(this.coreVersion).fontSize(12).fontColor(Theme.textSecondary)
            }
            .width('100%')
            Text('Pexiov HarmonyOS 客户端：ArkTS + ArkUI 原生界面，业务逻辑由 Kotlin Multiplatform 共享层提供。非官方客户端，与 pixiv 官方无关。')
              .fontSize(11)
              .fontColor(Theme.textMuted)
              .width('100%')
          }
          .padding(14)
          .borderRadius(Radius.medium)
          .backgroundColor(Theme.glass)
          .border({ width: 1, color: Theme.glassBorder })
        }
        .padding({ left: 16, right: 16, bottom: 28 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bgTop)
  }
}
