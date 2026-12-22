import { Radius } from '../common/Radius';
import { AppState } from '../common/AppState';
import { Route, ROUTE_HIDDEN } from '../common/Router';
import { postJson } from '../common/Http';
import { core, parseEngineInfo, sharedCoreVersion } from '../common/Bridge';
import { TranslationEngineInfo, MuteEntryJson } from '../common/Types';
import { Theme } from '../components/Glass';
import { Icon, ICON_FORWARD } from '../components/Icon';
import { HiddenMediaStore } from 'hidden_media';
import { safeToast, safeAlert, safeActionSheet } from '../common/Toast';
import { Prefs } from '../common/Prefs';
import { DOCK_BLUR_OPTIONS, DockBlurOption, normalizeDockBlurMode } from '../common/DockBlur';
import { SEGMENT_SCALE_IDLE, SEGMENT_SWITCH_CURVE, SEGMENT_SWITCH_MS } from '../common/SegmentMotion';

const VERSION_TAPS_TO_UNLOCK: number = 7;

/**
 * 设置页 — HarmonyOS Grouped List（ListItemGroup 20vp 圆角 + 0.5vp 缩进分割线）。
 * 由 Index 的 NavDestination 承载：系统默认圆形毛玻璃返回按钮 + 标题栏，页面不再绘制自定义返回行。
 */
@Component
export struct SettingsPage {
  onOpen: (route: Route) => void = () => {
  };
  onBack: () => void = () => {
  };
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('ambientDock') ambientDock: number = 1;
  @StorageProp('dockBlurMode') dockBlurMode: string = 'balanced';
  @StorageProp('showMineFavorites') showMineFavorites: number = 1;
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
    safeToast(this.getUIContext(), '已解除屏蔽');
  }

  private async liftAllMute(): Promise<void> {
    await this.state.clearMute();
    this.muteList = this.state.mute.slice();
    safeToast(this.getUIContext(), '已清空全部屏蔽');
  }

  private async applyContent(r18: boolean, r18g: boolean, showAi: boolean): Promise<void> {
    await this.state.updateContentSettings(r18, r18g, showAi);
    this.r18 = this.state.r18;
    this.r18g = this.state.r18g;
    this.showAi = this.state.showAi;
  }

  private async applyColumns(delta: number): Promise<void> {
    await this.state.updateAppearance(this.columns + delta, this.theme);
    this.columns = this.state.columns;
    safeToast(this.getUIContext(), '列数：' + this.columns + '（重新进入列表页生效）');
  }

  private async saveAi(): Promise<void> {
    await this.state.updateAiSettings(this.aiEnabled, this.aiEndpoint, this.aiModel, this.aiTargetLang, this.aiNoThinking, this.aiOllama, this.aiKey, this.aiRulesEnabled, this.aiRules);
    this.aiRules = this.state.aiRules;
    safeToast(this.getUIContext(), 'AI 翻译设置已保存');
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
        safeToast(this.getUIContext(), '再点击 ' + remain + ' 次');
      }
      return;
    }
    this.versionTaps = 0;
    await this.promptUnlockHidden();
  }

  private async promptUnlockHidden(): Promise<void> {
    safeAlert(this.getUIContext(), {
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
          safeToast(this.getUIContext(), '已解锁隐藏媒体，请进入后阅读说明并手动启用');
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
    safeToast(this.getUIContext(), '主题：' + this.state.themeLabel());
  }

  private async setDockBlurMode(mode: string): Promise<void> {
    const normalized = normalizeDockBlurMode(mode);
    if (normalized === normalizeDockBlurMode(this.dockBlurMode)) {
      return;
    }
    AppStorage.setOrCreate('dockBlurMode', normalized);
    try {
      await Prefs.putString('dock_blur_mode', normalized);
    } catch (e) {
    }
    safeToast(this.getUIContext(), 'Dock 模糊度：' + (normalized === 'off' ? '关闭' : (normalized === 'frosted' ? '磨砂' : '均衡')));
  }

  private async setShowMineFavorites(enabled: boolean): Promise<void> {
    AppStorage.setOrCreate('showMineFavorites', enabled ? 1 : 0);
    await Prefs.putBool('show_mine_favorites', enabled);
    safeToast(this.getUIContext(), enabled ? '已显示「我的」页星标入口' : '已隐藏「我的」页星标入口');
  }

  private async setAmbientDock(enabled: boolean): Promise<void> {
    AppStorage.setOrCreate('ambientDock', enabled ? 1 : 0);
    await Prefs.putBool('ambient_dock', enabled);
    safeToast(this.getUIContext(), enabled ? 'Dock 光感材质已开启' : '已恢复固定 Dock 材质');
  }

  private async setHiddenEnabled(enabled: boolean): Promise<void> {
    await HiddenMediaStore.get().setEnabled(enabled);
    this.hiddenEnabled = HiddenMediaStore.get().isEnabled();
    safeToast(this.getUIContext(), enabled ? '已启用隐藏媒体扩展' : '已关闭隐藏媒体扩展（数据保留）');
  }

  private groupDivider(): ListDividerOptions {
    const opt: ListDividerOptions = { strokeWidth: 0.5, color: Theme.divider, startMargin: 16, endMargin: 0 };
    return opt;
  }

  @Builder
  sectionTitle(title: string) {
    Text(title)
      .fontSize($r('sys.float.ohos_id_text_size_body3'))
      .fontColor(Theme.textSecondary)
      .width('100%')
      .padding({ left: 4, top: 16, bottom: 8 })
  }

  @Builder
  switchRow(title: string, subtitle: string, value: boolean, enabled: boolean, onChange: (v: boolean) => void) {
    Row({ space: 10 }) {
      Column({ space: 2 }) {
        Text(title).fontSize($r('sys.float.ohos_id_text_size_body1')).fontColor(Theme.textPrimary)
        if (subtitle.length > 0) {
          Text(subtitle)
            .fontSize($r('sys.float.ohos_id_text_size_body3'))
            .fontColor(Theme.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: value })
        .selectedColor(Theme.accent)
        .enabled(enabled)
        .onChange((isOn: boolean) => {
          onChange(isOn);
        })
    }
    .width('100%')
    .padding({ left: 16, right: 14, top: 11, bottom: 11 })
  }

  @Builder
  linkRow(title: string, subtitle: string, onTap: () => void) {
    Row({ space: 8 }) {
      Column({ space: 2 }) {
        Text(title).fontSize($r('sys.float.ohos_id_text_size_body1')).fontColor(Theme.textPrimary)
        if (subtitle.length > 0) {
          Text(subtitle).fontSize($r('sys.float.ohos_id_text_size_body3')).fontColor(Theme.textSecondary)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Icon({ name: ICON_FORWARD, iconSize: 16, color: Theme.textMuted })
    }
    .width('100%')
    .padding({ left: 16, right: 14, top: 13, bottom: 13 })
    // 官方 List 触控反馈：可点行按压态铺语义底色（stateStyles）。
    .stateStyles({
      normal: {
        .backgroundColor(Color.Transparent)
      },
      pressed: {
        .backgroundColor(Theme.bgElevated)
      },
    })
    .onClick(() => {
      onTap();
    })
  }

  @Builder
  aiInput(placeholder: string, value: string, password: boolean, onChange: (v: string) => void) {
    TextInput({ placeholder: placeholder, text: value })
      .type(password ? InputType.Password : InputType.Normal)
      .height(44)
      .fontSize($r('sys.float.ohos_id_text_size_body2'))
      .fontColor(Theme.textPrimary)
      .placeholderColor(Theme.textMuted)
      .backgroundColor(Theme.bgElevated)
      .borderRadius(Radius.small)
      .border({ width: 0 })
      .padding({ left: 12, right: 12 })
      .onChange((v: string) => {
        onChange(v);
      })
  }

  build() {
    List() {
      // ================= 内容过滤 =================
      ListItem() {
        this.sectionTitle('内容过滤')
      }
      ListItemGroup() {
        ListItem() {
          this.switchRow('显示 R-18 内容', '默认关闭；成人排行需登录并手动开启', this.r18, true, (v: boolean) => {
            this.applyContent(v, v ? this.r18g : false, this.showAi);
          })
        }
        ListItem() {
          this.switchRow('显示 R-18G 内容', '开启 G 会自动开启 R-18；关闭 R-18 会自动关闭 G', this.r18g, this.r18, (v: boolean) => {
            this.applyContent(this.r18 || v, v, this.showAi);
          })
        }
        ListItem() {
          this.switchRow('显示 AI 生成内容', '关闭后过滤 AI 标记作品', this.showAi, true, (v: boolean) => {
            this.applyContent(this.r18, this.r18g, v);
          })
        }
      }
      .width('100%')
      .borderRadius(Radius.group)
      .backgroundColor(Theme.bgCard)
      .clip(true)
      .divider(this.groupDivider())

      // ================= 外观 =================
      ListItem() {
        this.sectionTitle('外观')
      }
      ListItemGroup() {
        ListItem() {
          Row() {
            Text('作品列数').fontSize($r('sys.float.ohos_id_text_size_body1')).fontColor(Theme.textPrimary)
            Blank()
            Text('−')
              .fontSize($r('sys.float.ohos_id_text_size_headline8'))
              .fontColor(Theme.accent)
              .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .onClick(() => {
                this.applyColumns(-1);
              })
            Text('' + this.columns).fontSize($r('sys.float.ohos_id_text_size_body1')).fontColor(Theme.textPrimary)
            Text('+')
              .fontSize($r('sys.float.ohos_id_text_size_headline8'))
              .fontColor(Theme.accent)
              .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .onClick(() => {
                this.applyColumns(1);
              })
          }
          .width('100%')
          .padding({ left: 16, right: 10, top: 11, bottom: 11 })
        }
        ListItem() {
          this.linkRow('主题', '点击切换：深色 → 浅色 → 跟随系统', () => {
            this.cycleTheme();
          })
        }
        ListItem() {
          Row() {
            Column({ space: 4 }) {
              Text('Dock 模糊度').fontSize($r('sys.float.ohos_id_text_size_body1')).fontColor(Theme.textPrimary)
              Text('官方 backgroundBlurStyle 档位：关闭 / 均衡(默认) / 磨砂').fontSize($r('sys.float.ohos_id_text_size_body3')).fontColor(Theme.textMuted)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Row({ space: 6 }) {
              ForEach(DOCK_BLUR_OPTIONS, (opt: DockBlurOption) => {
                Text(opt.label)
                  .fontSize($r('sys.float.ohos_id_text_size_body3'))
                  .fontColor(this.dockBlurMode === opt.value ? Theme.textContrary : Theme.textSecondary)
                  .backgroundColor(this.dockBlurMode === opt.value ? Theme.accent : Theme.bgElevated)
                  .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                  .borderRadius(Radius.capsule)
                  .scale({ x: this.dockBlurMode === opt.value ? 1 : SEGMENT_SCALE_IDLE, y: this.dockBlurMode === opt.value ? 1 : SEGMENT_SCALE_IDLE })
                  .animation({ duration: SEGMENT_SWITCH_MS, curve: SEGMENT_SWITCH_CURVE })
                  .onClick(() => {
                    this.setDockBlurMode(opt.value);
                  })
              }, (opt: DockBlurOption) => opt.value)
            }
          }
          .width('100%')
          .padding({ left: 16, right: 12, top: 11, bottom: 11 })
        }
        ListItem() {
          this.switchRow('Dock 光感材质', '按环境光调整 Dock 底色的浓淡；关闭恢复固定档位', this.ambientDock !== 0, true, (v: boolean) => {
            this.setAmbientDock(v);
          })
        }
        ListItem() {
          this.switchRow('显示「星标」入口', '在「我的」页显示星标入口与角标；关闭后隐藏该入口（本地数据保留）', this.showMineFavorites !== 0, true, (v: boolean) => {
            this.setShowMineFavorites(v);
          })
        }
      }
      .width('100%')
      .margin({ top: 2 })
      .borderRadius(Radius.group)
      .backgroundColor(Theme.bgCard)
      .clip(true)
      .divider(this.groupDivider())

      // ================= 屏蔽管理 =================
      ListItem() {
        this.sectionTitle('屏蔽管理')
      }
      if (this.muteList.length === 0) {
        ListItem() {
          Text('暂无屏蔽条目。在作品详情长按标签、点击「屏蔽画师」或在画师主页屏蔽后会出现在这里。')
            .fontSize($r('sys.float.ohos_id_text_size_body2'))
            .fontColor(Theme.textMuted)
            .width('100%')
            .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        }
        .borderRadius(Radius.group)
        .backgroundColor(Theme.bgCard)
      } else {
        ListItemGroup() {
          ForEach(this.muteList, (entry: MuteEntryJson) => {
            ListItem() {
              Row({ space: 8 }) {
                Column({ space: 2 }) {
                  Text(this.muteKindLabel(entry.kind) + '：' + entry.label)
                    .fontSize($r('sys.float.ohos_id_text_size_body1'))
                    .fontColor(Theme.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  Text(entry.kind + ':' + entry.value)
                    .fontSize($r('sys.float.ohos_id_text_size_caption1'))
                    .fontColor(Theme.textMuted)
                    .width('100%')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text('解除')
                  .fontSize($r('sys.float.ohos_id_text_size_body2'))
                  .fontColor(Theme.accent)
                  .padding({ left: 10, right: 4, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.liftMute(entry);
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 12, top: 10, bottom: 10 })
            }
          }, (entry: MuteEntryJson) => entry.kind + ':' + entry.value)
          ListItem() {
            Row() {
              Text('全部解除')
                .fontSize($r('sys.float.ohos_id_text_size_body1'))
                .fontColor(Theme.danger)
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: 13, bottom: 13 })
                .onClick(() => {
                  this.liftAllMute();
                })
            }
            .width('100%')
          }
        }
        .width('100%')
        .borderRadius(Radius.group)
        .backgroundColor(Theme.bgCard)
        .clip(true)
        .divider(this.groupDivider())
      }

      // ================= 下载 =================
      ListItem() {
        this.sectionTitle('下载')
      }
      ListItemGroup() {
        ListItem() {
          this.switchRow('按「画师 - 标题 - id_p页」命名', '关闭时使用 pixiv_{id}_p{页} 命名', this.downloadRenamed, true, async (v: boolean) => {
            await this.state.updateDownloadSettings(v, this.downloadByType);
            this.downloadRenamed = this.state.downloadRenamed;
          })
        }
        ListItem() {
          this.switchRow('按类型分目录（插画 / 漫画 / 动图）', '关闭后直接保存到 Pexiov 目录', this.downloadByType, true, async (v: boolean) => {
            await this.state.updateDownloadSettings(this.downloadRenamed, v);
            this.downloadByType = this.state.downloadByType;
          })
        }
      }
      .width('100%')
      .borderRadius(Radius.group)
      .backgroundColor(Theme.bgCard)
      .clip(true)
      .divider(this.groupDivider())

      // ================= AI 翻译 =================
      ListItem() {
        this.sectionTitle('AI 翻译')
      }
      ListItemGroup() {
        ListItem() {
          this.switchRow('启用翻译', '翻译时原文会发送到你配置的服务', this.aiEnabled, true, (v: boolean) => {
            this.aiEnabled = v;
          })
        }
        ListItem() {
          this.switchRow('Ollama 本地服务', '开启后按 Ollama /api/chat 协议请求', this.aiOllama, true, (v: boolean) => {
            this.aiOllama = v;
          })
        }
        ListItem() {
          Column({ space: 8 }) {
            this.aiInput('服务地址（OpenAI 兼容 chat/completions）', this.aiEndpoint, false, (v: string) => {
              this.aiEndpoint = v;
            })
            this.aiInput('模型名', this.aiModel, false, (v: string) => {
              this.aiModel = v;
            })
            this.aiInput('API Key（加密保存到 Asset Store）', this.aiKey, true, (v: string) => {
              this.aiKey = v;
            })
            this.aiInput('目标语言（默认 简体中文）', this.aiTargetLang, false, (v: string) => {
              this.aiTargetLang = v;
            })
            TextArea({ placeholder: '翻译规则（prompt-inject / override 纯文本）', text: this.aiRules })
              .height(84)
              .fontSize($r('sys.float.ohos_id_text_size_body2'))
              .fontColor(Theme.textPrimary)
              .placeholderColor(Theme.textMuted)
              .backgroundColor(Theme.bgElevated)
              .borderRadius(Radius.small)
              .border({ width: 0 })
              .onChange((v: string) => {
                this.aiRules = v;
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 10, bottom: 12 })
        }
        ListItem() {
          this.switchRow('关闭思考模式（no_thinking / think=false）', '', this.aiNoThinking, true, (v: boolean) => {
            this.aiNoThinking = v;
          })
        }
        ListItem() {
          this.switchRow('启用附加翻译规则', '', this.aiRulesEnabled, true, (v: boolean) => {
            this.aiRulesEnabled = v;
          })
        }
        ListItem() {
          Column({ space: 8 }) {
            Row({ space: 10 }) {
              Button('保存', { type: ButtonType.Capsule })
                .fontSize($r('sys.float.ohos_id_text_size_button2'))
                .height(40)
                .layoutWeight(1)
                .backgroundColor(Theme.accent)
                .fontColor(Theme.textContrary)
                .onClick(() => {
                  this.saveAi();
                })
              Button(this.aiTesting ? '测试中…' : '测试翻译', { type: ButtonType.Capsule })
                .fontSize($r('sys.float.ohos_id_text_size_button2'))
                .height(40)
                .layoutWeight(1)
                .backgroundColor(Theme.bgElevated)
                .fontColor(Theme.textPrimary)
                .enabled(!this.aiTesting)
                .onClick(() => {
                  this.testAi();
                })
            }
            .width('100%')
            if (this.aiTestResult.length > 0) {
              Text(this.aiTestResult)
                .fontSize($r('sys.float.ohos_id_text_size_body3'))
                .fontColor(this.aiTestResult.startsWith('成功') ? Theme.success : Theme.danger)
                .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 14 })
        }
      }
      .width('100%')
      .borderRadius(Radius.group)
      .backgroundColor(Theme.bgCard)
      .clip(true)
      .divider(this.groupDivider())

      // ================= 隐藏媒体 =================
      ListItem() {
        this.sectionTitle('隐藏媒体')
      }
      ListItemGroup() {
        if (this.hiddenUnlocked) {
          ListItem() {
            this.switchRow('启用隐藏媒体扩展', '独立媒体库 / AVPlayer 播放器 / 媒体源管理；数据与 Pixiv 隔离', this.hiddenEnabled, true, (v: boolean) => {
              this.setHiddenEnabled(v);
            })
          }
          ListItem() {
            this.linkRow('进入隐藏媒体', '', () => {
              this.onOpen(new Route(ROUTE_HIDDEN));
            })
          }
          ListItem() {
            Row() {
              Text('关闭并保留数据')
                .fontSize($r('sys.float.ohos_id_text_size_body1'))
                .fontColor(Theme.danger)
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: 13, bottom: 13 })
                .onClick(async () => {
                  await HiddenMediaStore.get().disableAndReset();
                  this.hiddenEnabled = false;
                  safeToast(this.getUIContext(), '已关闭隐藏媒体扩展');
                })
            }
            .width('100%')
          }
        } else {
          ListItem() {
            Text('隐藏入口：在下方「关于 → 版本」连续点击 ' + VERSION_TAPS_TO_UNLOCK + ' 次解锁（已点击 ' + this.versionTaps + ' 次）')
              .fontSize($r('sys.float.ohos_id_text_size_body2'))
              .fontColor(Theme.textMuted)
              .width('100%')
              .padding({ left: 16, right: 16, top: 14, bottom: 14 })
          }
        }
      }
      .width('100%')
      .borderRadius(Radius.group)
      .backgroundColor(Theme.bgCard)
      .clip(true)
      .divider(this.groupDivider())

      // ================= 关于 =================
      ListItem() {
        this.sectionTitle('关于')
      }
      ListItemGroup() {
        ListItem() {
          Row() {
            Text('版本').fontSize($r('sys.float.ohos_id_text_size_body1')).fontColor(Theme.textPrimary)
            Blank()
            Text('1.6.119（跟随上游 v1.6.119）').fontSize($r('sys.float.ohos_id_text_size_body2')).fontColor(Theme.textSecondary)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 13, bottom: 13 })
          .stateStyles({
            normal: {
              .backgroundColor(Color.Transparent)
            },
            pressed: {
              .backgroundColor(Theme.bgElevated)
            },
          })
          .onClick(() => {
            this.onVersionTap();
          })
        }
        ListItem() {
          Row() {
            Text('共享核心').fontSize($r('sys.float.ohos_id_text_size_body1')).fontColor(Theme.textPrimary)
            Blank()
            Text(this.coreVersion).fontSize($r('sys.float.ohos_id_text_size_body2')).fontColor(Theme.textSecondary)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 13, bottom: 13 })
        }
        ListItem() {
          Text('Pexiov HarmonyOS 客户端：ArkTS + ArkUI 原生界面，业务逻辑由 Kotlin Multiplatform 共享层提供。非官方客户端，与 pixiv 官方无关。')
            .fontSize($r('sys.float.ohos_id_text_size_body3'))
            .fontColor(Theme.textMuted)
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 14 })
        }
      }
      .width('100%')
      .borderRadius(Radius.group)
      .backgroundColor(Theme.bgCard)
      .clip(true)
      .divider(this.groupDivider())

      ListItem() {
        Column().width('100%').height(8)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16 })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .contentEndOffset(this.bottomIndicatorHeight + 24)
  }
}
