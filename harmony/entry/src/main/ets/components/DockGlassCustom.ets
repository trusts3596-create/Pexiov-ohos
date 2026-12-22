import { curves } from '@kit.ArkUI';
import { Radius } from '../common/Radius';
import { Haptics } from '../common/Haptics';
import { Motion } from '../common/Motion';
import { DockMotion } from '../common/DockMotion';
import { dockBlurFactor, dockBlurScale, dockBlurStyle, dockScrimFor, normalizeDockBlurMode } from '../common/DockBlur';
import { Theme } from './Glass';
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

const DOCK_TABS: DockTabItem[] = [
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND_FILL, label: '推荐' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING_FILL, label: '排行' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: '搜索' },
  { id: 3, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: '我的' },
];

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

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // 动态模糊层：仅在此层插值 backdropBlur，避免 backdropBlur(0) 覆盖底座材质模糊。
      Row()
        .width('94%')
        .constraintSize({ maxWidth: 560 })
        .height(DOCK_HEIGHT)
        .borderRadius(Radius.large)
        .clip(true)
        .backdropBlur(this.dockBlur * dockBlurFactor(normalizeDockBlurMode(this.dockBlurMode)))
        .hitTestBehavior(HitTestMode.None)

      Stack({ alignContent: Alignment.TopStart }) {
        Stack({ alignContent: Alignment.TopStart }) {
          Row()
            .width(Math.max(this.dockTabWidth - DOCK_SLIDER_GAP * 2, 0))
            .height(DOCK_HEIGHT - 8)
            .borderRadius(Radius.group)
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
                Text(item.label)
                  .fontSize(10)
                  .fontWeight(this.highlightTab() === item.id ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.highlightTab() === item.id ? Theme.accent : Theme.textSecondary)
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
        // 折射边缘与高光层：纯装饰，禁用事件拦截，仅 Tab 槽位响应点击。
        Row()
          .width('100%')
          .height('100%')
          .borderRadius(Radius.large)
          .border({ width: Theme.dockBorderWidth, color: Theme.dockBorder })
          .linearGradient({
            angle: 180,
            colors: [['#1FFFFFFF', 0], ['#0AFFFFFF', 0.4], ['#00000000', 0.65]],
          })
          .hitTestBehavior(HitTestMode.None)
      }
      .width('94%')
      .constraintSize({ maxWidth: 560 })
      .height(DOCK_HEIGHT)
      .borderRadius(Radius.large)
      .backgroundBlurStyle(dockBlurStyle(normalizeDockBlurMode(this.dockBlurMode)), {
        adaptiveColor: AdaptiveColor.DEFAULT,
        scale: dockBlurScale(normalizeDockBlurMode(this.dockBlurMode)),
      })
      .backgroundColor(this.dockScrim())
      // 低频光感变化（<=1 次/秒）用 620ms 缓动过渡，避免 Dock 底色跳变断层。
      .animation({ duration: Motion.MATERIAL_EASE_MS, curve: Curve.EaseOut })
      .shadow({ radius: 24, color: Theme.dockShadow, offsetX: 0, offsetY: 6 })
      .clip(true)
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 24 }))
        .animation({ duration: Motion.DOCK_FADE_MS, curve: Curve.EaseOut }))
    }
    .width('100%')
    .height(DOCK_HEIGHT + Math.max(this.bottomIndicatorHeight - 8, 12))
    .padding({ bottom: Math.max(this.bottomIndicatorHeight - 8, 12) })
    .translate({ y: this.hideShift * (DOCK_HEIGHT + Math.max(this.bottomIndicatorHeight - 8, 12) + 16) })
    .opacity(1 - this.hideShift)
    .hitTestBehavior(this.hideShift > 0.5 ? HitTestMode.None : HitTestMode.Transparent)
  }
}
