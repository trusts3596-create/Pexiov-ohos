import { curves } from '@kit.ArkUI';
import uiMaterial from '@ohos.arkui.uiMaterial';
import { Radius } from '../common/Radius';
import { Haptics } from '../common/Haptics';
import { Motion } from '../common/Motion';
import { DockMotion } from '../common/DockMotion';
import { DOCK_BLUR_FROSTED, DOCK_BLUR_OFF, dockBlurFactor, dockBlurScale, dockBlurStyle, dockScrimFor, normalizeDockBlurMode } from '../common/DockBlur';
import { Theme } from './Glass';
import { I18n } from '../common/I18n';
import {
  Icon,
  ICON_PROFILE,
  ICON_PROFILE_FILL,
  ICON_RANKING,
  ICON_RANKING_FILL,
  ICON_RECOMMEND,
  ICON_RECOMMEND_FILL,
  ICON_SEARCH,
} from './Icon';

interface DockTabItem {
  id: number;
  icon: string;
  iconSelected: string;
  label: string;
}

// labelField = 多语言 key；tabLabelZh 为简体中文回退（I18n 缺译文时使用，不裸露 key）。
const DOCK_TABS: DockTabItem[] = [
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND_FILL, label: 'tab_recommend' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING_FILL, label: 'tab_ranking' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: 'tab_search' },
  { id: 3, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: 'tab_profile' },
];

function dockLabelZh(id: number): string {
  if (id === 0) {
    return '推荐';
  }
  if (id === 1) {
    return '排行';
  }
  if (id === 2) {
    return '搜索';
  }
  return '我的';
}

const DOCK_HEIGHT: number = 60;
const DOCK_PAD: number = 4;
const DOCK_SLIDER_GAP: number = 2;
const DOCK_BLUR_MAX: number = 24;

/**
 * 自绘悬浮毛玻璃 Dock（默认启用轨道）。
 * 独立组件：与 DockHdsNative.ets 通过 common/DockSwitch.ets 单一开关切换。
 * 材质：官方 backgroundBlurStyle(COMPONENT_THICK) + 低不透明中性 scrim + 顶层高光/细边 + 漫反射阴影；
 * 交互：滑块 PanGesture 拖动 + spring 吸附 + 触感反馈，仅 Tab 槽位响应点击。
 */
@Component
export struct DockGlassCustom {
  @Prop @Watch('onActiveTabChanged') activeTab: number = 0;
  onSelect: (id: number) => void = () => {
  };
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('ambientLevel') ambientLevel: number = 1;
  @StorageProp('ambientBlend') ambientBlend: number = 0.5;
  @StorageProp('ambientDock') ambientDock: number = 1;
  @StorageProp('dockBlurMode') dockBlurMode: string = 'balanced';
  @StorageProp('dockHidden') @Watch('onDockHiddenChanged') dockHidden: number = 0;
  @State hideShift: number = 0;
  @StorageProp('dockMotion') @Watch('onDockMotion') dockMotion: number = 0;
  @State dockWidth: number = 0;
  @State dockTabWidth: number = 0;
  @State sliderX: number = 0;
  @State dragHover: number = -1;
  @State dockBlur: number = 0;
  @State sliderScale: number = 1;
  private dragging: boolean = false;
  private dragStartX: number = 0;
  private lastVelocityX: number = 0;

  /** 列表向下浏览收起 / 回滑展开：平滑下移淡出并复位拖拽瞬态。 */
  onDockHiddenChanged(): void {
    const target = this.dockHidden === 1 ? 1 : 0;
    if (target === 1 && this.dragging) {
      this.resetDockTransient();
    }
    this.getUIContext().animateTo({ duration: Motion.DOCK_RELEASE_MS, curve: Curve.EaseOut }, () => {
      this.hideShift = target;
    });
  }

  /** 父级 Tab 变化（点选/返回历史/切换）时同步滑块，避免选中态与滑块错位。 */
  onActiveTabChanged(): void {
    if (!this.dragging) {
      this.animateSliderTo(this.activeTab);
    }
  }

  private highlightTab(): number {
    return this.dragHover >= 0 ? this.dragHover : this.activeTab;
  }

  private clampDockX(x: number): number {
    const maxX = this.dockTabWidth * (DOCK_TABS.length - 1);
    if (x < 0) {
      return 0;
    }
    if (x > maxX) {
      return maxX;
    }
    return x;
  }

  private nearestTabForX(x: number): number {
    if (this.dockTabWidth <= 0) {
      return this.activeTab;
    }
    const idx = Math.round(x / this.dockTabWidth);
    return Math.max(0, Math.min(DOCK_TABS.length - 1, idx));
  }

  private animateSliderTo(id: number): void {
    if (this.dockTabWidth <= 0) {
      return;
    }
    const targetX = this.clampDockX(id * this.dockTabWidth);
    this.dragHover = -1;
    this.getUIContext().animateTo({
      duration: Motion.TAB_SLIDER_MS,
      curve: curves.springMotion(0.32, 0.9),
    }, () => {
      this.sliderX = targetX;
    });
  }

  private onDockTap(id: number): void {
    if (id === this.activeTab) {
      return;
    }
    Haptics.light();
    this.dragging = false;
    this.dragHover = -1;
    this.animateSliderTo(id);
    this.onSelect(id);
  }

  private onDockAreaChange(width: number): void {
    if (width <= 0) {
      return;
    }
    if (Math.abs(width - this.dockWidth) > 0.5) {
      this.dockWidth = width;
      this.dockTabWidth = Math.max((width - DOCK_PAD * 2) / DOCK_TABS.length, 0);
      if (this.dragging) {
        this.resetDockTransient();
      } else {
        this.sliderX = this.clampDockX(this.activeTab * this.dockTabWidth);
      }
    }
  }

  private onDockPanStart(): void {
    if (this.dockTabWidth <= 0) {
      return;
    }
    this.dragging = true;
    this.dragStartX = this.clampDockX(this.sliderX);
    this.lastVelocityX = 0;
    this.dragHover = this.activeTab;
    DockMotion.report(0.3);
  }

  private onDockPanUpdate(offsetX: number, velocityX: number): void {
    if (this.dockTabWidth <= 0) {
      return;
    }
    const x = this.clampDockX(this.dragStartX + offsetX);
    this.sliderX = x;
    this.lastVelocityX = velocityX;
    const hover = this.nearestTabForX(x);
    if (hover !== this.dragHover) {
      this.dragHover = hover;
      Haptics.light();
    }
    DockMotion.dragVelocity(velocityX);
  }

  private onDockPanEnd(velocityX: number): void {
    if (!this.dragging) {
      return;
    }
    DockMotion.release();
    const v = Math.abs(velocityX) > 0 ? velocityX : this.lastVelocityX;
    // 连续位移 + 速度预测吸附（0.06s 前瞻）并 clamp 到 Dock 边界。
    const predicted = this.clampDockX(this.sliderX + v * 0.06);
    const target = this.nearestTabForX(predicted);
    this.dragging = false;
    this.dragHover = -1;
    if (this.dockTabWidth <= 0) {
      return;
    }
    const targetX = this.clampDockX(target * this.dockTabWidth);
    this.getUIContext().animateTo({
      duration: Motion.DOCK_SNAP_MS,
      curve: curves.springMotion(0.32, 0.9),
    }, () => {
      this.sliderX = targetX;
    });
    if (target !== this.activeTab) {
      this.onSelect(target);
    }
    this.lastVelocityX = 0;
    Haptics.light();
  }

  private onDockPanCancel(): void {
    if (this.dragging) {
      this.lastVelocityX = 0;
      this.resetDockTransient();
    }
  }

  private onDockMotion(): void {
    if (this.dockMotion <= 0) {
      this.getUIContext().animateTo({ duration: Motion.DOCK_RELEASE_MS, curve: Curve.EaseOut }, () => {
        this.dockBlur = 0;
        this.sliderScale = 1;
      });
      return;
    }
    this.dockBlur = Math.min(DOCK_BLUR_MAX, this.dockMotion * DOCK_BLUR_MAX);
    if (this.dragging) {
      this.sliderScale = 1 + 0.06 * this.dockMotion;
    }
  }

  private resetDockTransient(): void {
    this.dragging = false;
    this.dragHover = -1;
    this.lastVelocityX = 0;
    DockMotion.release();
    if (this.dockTabWidth > 0) {
      this.sliderX = this.clampDockX(this.activeTab * this.dockTabWidth);
    }
    this.getUIContext().animateTo({ duration: Motion.DOCK_RELEASE_MS, curve: Curve.EaseOut }, () => {
      this.dockBlur = 0;
      this.sliderScale = 1;
    });
  }

  private dockScrim(): string {
    return dockScrimFor(normalizeDockBlurMode(this.dockBlurMode), Theme.isLight(), this.ambientDock !== 0, this.ambientLevel, this.ambientBlend);
  }

  /** API 26 系统沉浸材质能力（真机能力检测，不支持时回退 blur+scrim 旧链路）。 */
  private systemMaterialOn(): boolean {
    return uiMaterial.isImmersiveMaterialSupported();
  }

  /** 官方系统材质：由系统接管背景/描边/阴影，模糊档位映射五档厚度，底色沿用档位/光感 scrim token；
   *  interactive 开启官方交互形变，lightEffect 开启触摸光感反射（官方默认白色高光）。 */
  private dockSystemMaterial(): uiMaterial.Material {
    const mode = normalizeDockBlurMode(this.dockBlurMode);
    const style = mode === DOCK_BLUR_OFF ? uiMaterial.ImmersiveStyle.ULTRA_THIN :
      (mode === DOCK_BLUR_FROSTED ? uiMaterial.ImmersiveStyle.THICK : uiMaterial.ImmersiveStyle.REGULAR);
    return new uiMaterial.ImmersiveMaterial({
      style: style,
      materialColor: this.dockScrim(),
      applyShadow: true,
      interactive: true,
      lightEffect: { color: Color.White },
    });
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // 动态模糊层：仅在此层插值 backdropBlur，避免 backdropBlur(0) 覆盖底座材质模糊。
      Row()
        .width('94%')
        .constraintSize({ maxWidth: 560 })
        .height(DOCK_HEIGHT)
        .borderRadius(Radius.capsule)
        .clip(true)
        .backdropBlur(this.dockBlur * dockBlurFactor(normalizeDockBlurMode(this.dockBlurMode)))
        .hitTestBehavior(HitTestMode.None)

      Stack({ alignContent: Alignment.TopStart }) {
        Stack({ alignContent: Alignment.TopStart }) {
          Row()
            .width(Math.max(this.dockTabWidth - DOCK_SLIDER_GAP * 2, 0))
            .height(DOCK_HEIGHT - 8)
            .borderRadius(Radius.capsule)
            .backgroundColor(Theme.dockSlider)
            .scale({ x: this.sliderScale, y: this.sliderScale })
            .translate({ x: this.sliderX + DOCK_SLIDER_GAP, y: 4 })
            .hitTestBehavior(HitTestMode.None)
          Row() {
            ForEach(DOCK_TABS, (item: DockTabItem) => {
              Column({ space: 3 }) {
                Icon({
                  name: this.highlightTab() === item.id ? item.iconSelected : item.icon,
                  iconSize: 21,
                  color: this.highlightTab() === item.id ? Theme.accent : Theme.textSecondary,
                })
                Text(I18n.t(item.label, dockLabelZh(item.id)))
                  .fontSize(10)
                  .fontWeight(this.highlightTab() === item.id ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.highlightTab() === item.id ? Theme.accent : Theme.textSecondary)
                  // 英文/长词兜底：4 槽位等分，单行省略不挤出胶囊。
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .textAlign(TextAlign.Center)
              }
              .layoutWeight(1)
              .height(DOCK_HEIGHT)
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                this.onDockTap(item.id);
              })
            }, (item: DockTabItem) => '' + item.id)
          }
          .width('100%')
          .height(DOCK_HEIGHT)
          .gesture(
            PanGesture({ direction: PanDirection.Horizontal, distance: 2 })
              .onActionStart(() => {
                this.onDockPanStart();
              })
              .onActionUpdate((event: GestureEvent) => {
                this.onDockPanUpdate(event.offsetX, event.velocityX);
              })
              .onActionEnd((event: GestureEvent) => {
                this.onDockPanEnd(event.velocityX);
              })
              .onActionCancel(() => {
                this.onDockPanCancel();
              }),
          )
        }
        .width('100%')
        .height(DOCK_HEIGHT)
        .padding({ left: DOCK_PAD, right: DOCK_PAD })
        .onAreaChange((oldValue: Area, newValue: Area) => {
          this.onDockAreaChange(Number(newValue.width));
        })
        // 发丝描边层：官方 dockBorder 语义 token，无手绘渐变/高光贴图，禁事件拦截。
        Row()
          .width('100%')
          .height('100%')
          .borderRadius(Radius.capsule)
          .border({ width: Theme.dockBorderWidth, color: Theme.dockBorder })
          .hitTestBehavior(HitTestMode.None)
      }
      .width('94%')
      .constraintSize({ maxWidth: 560 })
      .height(DOCK_HEIGHT)
      .borderRadius(Radius.capsule)
      // API 26 官方系统材质优先：systemMaterial 接管背景/描边/阴影；能力不支持时回退 blur+scrim 旧链路（互斥不叠加）。
      .backgroundBlurStyle(this.systemMaterialOn() ? BlurStyle.NONE : dockBlurStyle(normalizeDockBlurMode(this.dockBlurMode)), {
        adaptiveColor: AdaptiveColor.DEFAULT,
        scale: this.systemMaterialOn() ? 0 : dockBlurScale(normalizeDockBlurMode(this.dockBlurMode)),
      })
      .backgroundColor(this.dockScrim())
      // 低频光感/档位变化（<=1 次/秒）用 620ms 缓动过渡，避免 Dock 底色跳变断层。
      .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })
      .border(this.systemMaterialOn() ? { width: 0, color: Color.Transparent } : { width: Theme.dockBorderWidth, color: Theme.dockBorder })
      .shadow(this.systemMaterialOn() ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 } :
        { radius: 24, color: Theme.dockShadow, offsetX: 0, offsetY: 6 })
      .systemMaterial(this.systemMaterialOn() ? this.dockSystemMaterial() : undefined)
      .clip(true)
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 24 }))
        .animation({ duration: Motion.DOCK_FADE_MS, curve: Curve.EaseOut }))
    }
    .width('100%')
    .height(DOCK_HEIGHT + Math.max(this.bottomIndicatorHeight - 8, 12))
    .padding({ bottom: Math.max(this.bottomIndicatorHeight - 8, 12) })
    .translate({ y: this.hideShift * (DOCK_HEIGHT + Math.max(this.bottomIndicatorHeight - 8, 12) + 16) })
    .opacity(1 - this.hideShift)
    .hitTestBehavior(this.hideShift > 0.5 ? HitTestMode.None : HitTestMode.Default)
    .zIndex(20)
  }
}
