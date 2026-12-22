import { SymbolGlyphModifier } from '@kit.ArkUI';
import { HdsTabs, HdsTabsController, HdsAnimationMode, HdsTabsFloatingStyle, hdsMaterial, BlurStrategy } from '@kit.UIDesignKit';
import { Motion } from '../common/Motion';
import { dockBlurScale, dockBlurStyle, normalizeDockBlurMode } from '../common/DockBlur';
import { Route } from '../common/Router';
import { Theme } from './Glass';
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

const HDS_TABS: HdsTabItem[] = [
  { id: 0, icon: ICON_RECOMMEND, iconSelected: ICON_RECOMMEND_FILL, label: '推荐' },
  { id: 1, icon: ICON_RANKING, iconSelected: ICON_RANKING_FILL, label: '排行' },
  { id: 2, icon: ICON_SEARCH, iconSelected: ICON_SEARCH, label: '搜索' },
  { id: 3, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: '我的' },
];

/**
 * 官方 @kit.UIDesignKit HdsTabs 导航壳层（唯一轨道）。
 * 竖屏（<600vp）：官方底部页签栏（barPosition End），API 26 悬浮材质由系统托管；
 * 横屏（>=600vp）：官方侧栏（barPosition Start + vertical），底部底栏随官方属性整体卸载。
 * 依赖 API 26 hms SDK；兼容基线需 >= 6.1.0(23)（barFloatingStyle/hdsMaterial）。
 * 运行时注意：LMR-AL00 缺少 ohos_hmos_hds_tab_pattern，barFloatingStyle 会降级为原生整宽底栏。
 */
@Component
export struct DockHdsNative {
  @Prop @Watch('onActiveTabChanged') activeTab: number = 0;
  onSelect: (id: number) => void = () => {
  };
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('windowWidthVp') windowWidthVp: number = 0;
  @StorageProp('dockBlurMode') dockBlurMode: string = 'balanced';
  @StorageProp('dockHidden') @Watch('onDockHiddenChanged') dockHidden: number = 0;
  onOpen: (route: Route) => void = () => {
  };
  onEditingChange: (editing: boolean) => void = () => {
  };
  activeTickFor: (tab: number) => number = () => 0;
  @State visited: number[] = [0];

  private isLandscape(): boolean {
    return this.windowWidthVp >= 600;
  }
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

  private tabBarOf(item: HdsTabItem): BottomTabBarStyle {
    const sym: TabBarSymbol = {
      normal: new SymbolGlyphModifier(symbolOf(item.icon)).fontColor([Theme.textSecondary]),
      selected: new SymbolGlyphModifier(symbolOf(item.iconSelected)).fontColor([Theme.accent]),
    };
    return BottomTabBarStyle.of(sym, item.label);
  }

  private floatingStyle(): HdsTabsFloatingStyle {
    const mode = normalizeDockBlurMode(this.dockBlurMode);
    const style: HdsTabsFloatingStyle = {
      barSideMargin: 12,
      barBottomMargin: Math.max(this.bottomIndicatorHeight, 0),
      // API 26 hdsMaterial 公开：MaterialType.NONE/ADAPTIVE、MaterialLevel.ADAPTIVE；
      // HdsTabsFloatingStyle 仅提供 thermoCtrl/systemMaterialEffect 系统托管，SDK 无公开
      // 「ambient lux → material」直通接口，因此不在此写死手绘遮罩，光感由系统自适应承担。
      systemMaterialEffect: {
        materialType: mode === 'off' ? hdsMaterial.MaterialType.NONE : hdsMaterial.MaterialType.ADAPTIVE,
        materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
      },
      thermoCtrl: mode !== 'off',
    };
    return style;
  }

  private onTabBarClick(index: number): void {
    if (this.visited.indexOf(index) < 0) {
      this.visited = this.visited.concat([index]);
    }
  }

  build() {
    HdsTabs({ barPosition: BarPosition.End, index: this.activeTab, controller: this.controller }) {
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
    // 官方横竖屏互斥：>=600vp 属性切官方侧栏（Start+vertical），底部底栏由官方组件整体卸载。
    .barPosition(this.isLandscape() ? BarPosition.Start : BarPosition.End)
    .vertical(this.isLandscape())
    .padding({ bottom: this.isLandscape() ? 0 : Math.max(this.bottomIndicatorHeight, 0) })
    .barMode(BarMode.Fixed)
    .barFloatingStyle(this.floatingStyle())
    .blurStrategy(normalizeDockBlurMode(this.dockBlurMode) === 'off' ? BlurStrategy.DISABLE :
      (normalizeDockBlurMode(this.dockBlurMode) === 'frosted' ? BlurStrategy.ENABLE : BlurStrategy.ADAPTIVE))
    // 官方 HdsTabs 模糊档位透传（API 26 SDK barBackgroundBlurStyle 公开支持）；不额外叠加手绘遮罩，
    // 悬浮材质由系统 barFloatingStyle/systemMaterialEffect 托管。
    .barBackgroundBlurStyle(dockBlurStyle(normalizeDockBlurMode(this.dockBlurMode)), {
      adaptiveColor: AdaptiveColor.DEFAULT,
      scale: dockBlurScale(normalizeDockBlurMode(this.dockBlurMode)),
    })
    .animationDuration(Motion.TAB_SLIDER_MS)
    .onTabBarClick((index: number) => {
      this.onTabBarClick(index);
    })
    .onChange((index: number) => {
      this.onSelect(index);
    })
  }
}
