import { SymbolGlyphModifier } from '@kit.ArkUI';
import {
  HdsTabs,
  HdsTabsController,
  HdsAnimationMode,
  HdsTabsFloatingStyle,
  HdsBarWidthRangeOptions,
  DividerMode,
  hdsMaterial,
  BlurStrategy,
} from '@kit.UIDesignKit';
import { dockBlurScale, dockBlurStyle, normalizeDockBlurMode } from '../common/DockBlur';
import { Route } from '../common/Router';
import { I18n } from '../common/I18n';
import {
  symbolOf,
  ICON_PROFILE,
  ICON_PROFILE_FILL,
  ICON_RANKING,
  ICON_RANKING_FILL,
  ICON_RECOMMEND,
  ICON_RECOMMEND_FILL,
  ICON_SEARCH,
} from './Icon';
import { RecommendPage } from '../pages/RecommendPage';
import { RankingPage } from '../pages/RankingPage';
import { SearchPage } from '../pages/SearchPage';
import { ProfilePage } from '../pages/ProfilePage';

interface HdsTabItem {
  id: number;
  icon: string;
  iconSelected: string;
  label: string;
}

// label = 多语言 key；hdsLabelZh 为简体中文回退（I18n 缺译文时使用）。
const HDS_TABS: HdsTabItem[] = [
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND_FILL, label: 'tab_recommend' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING_FILL, label: 'tab_ranking' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: 'tab_search' },
  { id: 3, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: 'tab_profile' },
];

function hdsLabelZh(id: number): string {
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

/** 竖屏悬浮胶囊高度（vp）：收进官方紧凑区间 56–60vp（原 56 + 手势条 = 89vp）。 */
const HDS_BAR_HEIGHT: number = 58;

/**
 * 悬浮胶囊宽度（vp，HdsTabs 官方按容器宽度分档）：426vp 竖屏取 smallWidth=360vp，
 * 左右各留 ~33vp（原 296vp / ~65vp），4 槽位 ≈90vp 等分、居中悬浮。
 */
const HDS_BAR_WIDTH: HdsBarWidthRangeOptions = {
  smallWidth: 360,
  mediumWidth: 384,
  largeWidth: 420,
};

/**
 * 官方 @kit.UIDesignKit HdsTabs 导航壳层（竖屏单态）。
 * 照抄官方样例 sample_in_harmonyos（HomeView / TabBuilder）：
 *   HdsTabs + BottomTabBarStyle（系统符号单色渲染 + 语义色）
 *   + barOverlap(true) + barFloatingStyle(IMMERSIVE 系统材质 + GENTLE/EXQUISITE 档 + adaptToHandedness)
 * 仅保留竖屏底部悬浮胶囊栏；横屏适配（Side Rail）已完全弃用（不维护、不复测）。
 */
@Component
export struct DockHdsNative {
  @Prop @Watch('onActiveTabChanged') activeTab: number = 0;
  onSelect: (id: number) => void = () => {
  };
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('dockBlurMode') @Watch('onDockBlurModeChanged') dockBlurMode: string = 'balanced';
  @StorageProp('dockHidden') @Watch('onDockHiddenChanged') dockHidden: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  onEditingChange: (editing: boolean) => void = () => {
  };
  activeTickFor: (tab: number) => number = () => 0;
  @State visited: number[] = [0];

  private controller: HdsTabsController = new HdsTabsController();

  aboutToAppear(): void {
    if (this.activeTab > 0 && this.visited.indexOf(this.activeTab) < 0) {
      this.visited = this.visited.concat([this.activeTab]);
    }
  }

  onDockHiddenChanged(): void {
    try {
      if (this.dockHidden === 1) {
        this.controller.applyHideAnimation(HdsAnimationMode.SCROLL_ANIMATION);
      } else {
        this.controller.applyShowAnimation(HdsAnimationMode.SCROLL_ANIMATION);
      }
    } catch (e) {
    }
  }

  onActiveTabChanged(): void {
    if (this.visited.indexOf(this.activeTab) < 0) {
      this.visited = this.visited.concat([this.activeTab]);
    }
    try {
      this.controller.changeIndex(this.activeTab);
    } catch (e) {
    }
  }

  onDockBlurModeChanged(): void {
    // 材质档位参数变更经 @StorageProp 重新构建 barFloatingStyle。
  }

  /** 官方 BottomTabBarStyle：系统符号单色渲染 + 系统语义色（icon_primary / icon_emphasize / font_primary）。 */
  private tabBarOf(item: HdsTabItem): BottomTabBarStyle {
    const normal: SymbolGlyphModifier = new SymbolGlyphModifier(symbolOf(item.icon))
      .renderingStrategy(SymbolRenderingStrategy.SINGLE)
      .fontColor([$r('sys.color.icon_primary')]);
    const selected: SymbolGlyphModifier = new SymbolGlyphModifier(symbolOf(item.iconSelected))
      .renderingStrategy(SymbolRenderingStrategy.SINGLE)
      .fontColor([$r('sys.color.icon_emphasize')]);
    // 官方 BottomTabBarStyle 文字直接走多语言词条（长词由系统胶囊栏截断）。
    return BottomTabBarStyle.of({ normal: normal, selected: selected }, I18n.t(item.label, hdsLabelZh(item.id)))
      .labelStyle({
        unselectedColor: $r('sys.color.font_primary'),
        font: { size: 10, weight: FontWeight.Medium },
      })
      .padding({ left: 0, right: 0, top: 0, bottom: 0 })
      .verticalAlign(VerticalAlign.Center);
  }

  /** 官方悬浮材质配置：竖屏底部悬浮胶囊；材质档位映射 blurMode（off→NONE / balanced→IMMERSIVE+ADAPTIVE / frosted→IMMERSIVE+EXQUISITE）。 */
  private floatingStyle(): HdsTabsFloatingStyle {
    const mode = normalizeDockBlurMode(this.dockBlurMode);
    const style: HdsTabsFloatingStyle = {
      adaptToHandedness: true,
      barWidth: HDS_BAR_WIDTH,
      barBottomMargin: this.bottomIndicatorHeight > 0 ? this.bottomIndicatorHeight : $r('sys.float.padding_level8'),
      systemMaterialEffect: {
        materialType: mode === 'off' ? hdsMaterial.MaterialType.NONE : hdsMaterial.MaterialType.IMMERSIVE,
        materialLevel: mode === 'frosted' ? hdsMaterial.MaterialLevel.EXQUISITE : hdsMaterial.MaterialLevel.ADAPTIVE,
      },
    };
    return style;
  }

  private onTabBarClick(index: number): void {
    if (this.visited.indexOf(index) < 0) {
      this.visited = this.visited.concat([index]);
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
    HdsTabs({ controller: this.controller, index: this.activeTab }) {
      TabContent() {
        if (this.visited.indexOf(0) >= 0) {
          Column() {
            RecommendPage({
              onOpen: (r: Route) => {
                this.onOpen(r);
              },
              activeTick: this.activeTickFor(0),
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(HDS_TABS[0]))

      TabContent() {
        if (this.visited.indexOf(1) >= 0) {
          Column() {
            RankingPage({
              onOpen: (r: Route) => {
                this.onOpen(r);
              },
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(HDS_TABS[1]))

      TabContent() {
        if (this.visited.indexOf(2) >= 0) {
          Column() {
            SearchPage({
              onOpen: (r: Route) => {
                this.onOpen(r);
              },
              onEditingChange: (editing: boolean) => {
                this.onEditingChange(editing);
                try {
                  if (editing) {
                    this.controller.applyHideAnimation(HdsAnimationMode.CLICK_ANIMATION);
                  } else {
                    this.controller.applyShowAnimation(HdsAnimationMode.CLICK_ANIMATION);
                  }
                } catch (e) {
                }
              },
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(HDS_TABS[2]))

      TabContent() {
        if (this.visited.indexOf(3) >= 0) {
          Column() {
            ProfilePage({
              onOpen: (r: Route) => {
                this.onOpen(r);
              },
              activeTick: this.activeTickFor(3),
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(HDS_TABS[3]))
    }
    .width('100%')
    .height('100%')
    // 竖屏单态：仅底部悬浮胶囊栏（横屏 Side Rail 已下线）。
    .barPosition(BarPosition.End)
    .barHeight(HDS_BAR_HEIGHT)
    .barOverlap(true)
    .barFloatingStyle(this.floatingStyle())
    .barBackgroundBlurStyle(BlurStyle.NONE, {
      adaptiveColor: AdaptiveColor.DEFAULT,
      scale: 1,
    })
    .blurStrategy(normalizeDockBlurMode(this.dockBlurMode) === 'off' ? BlurStrategy.DISABLE :
      (normalizeDockBlurMode(this.dockBlurMode) === 'frosted' ? BlurStrategy.ENABLE : BlurStrategy.ADAPTIVE))
    .divider({ mode: DividerMode.FOLLOW_SCROLL })
    .onTabBarClick((index: number) => {
      this.onTabBarClick(index);
    })
    .onChange((index: number) => {
      this.onSelect(index);
    })
    }
    .width('100%')
    .height('100%')
  }
}
