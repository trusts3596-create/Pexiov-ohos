import { SymbolGlyphModifier } from '@kit.ArkUI';
import { HdsTabs, HdsTabsController, HdsAnimationMode, HdsTabsFloatingStyle, hdsMaterial } from '@kit.UIDesignKit';
import { Motion } from '../common/Motion';
import { dockBlurScale, dockBlurStyle, normalizeDockBlurMode } from '../common/DockBlur';
import { Route } from '../common/Router';
import { Theme } from './Glass';
import {
  symbolOf,
  ICON_FAVORITES,
  ICON_FAVORITES_FILL,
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
import { FavoritesPage } from '../pages/FavoritesPage';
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
  { id: 3, icon: ICON_FAVORITES, iconSelected: ICON_FAVORITES_FILL, label: '星标' },
  { id: 4, icon: ICON_PROFILE, iconSelected: ICON_PROFILE_FILL, label: '我的' },
];

/**
 * 官方 @kit.UIDesignKit HdsTabs 竖屏导航壳层（备用轨道，由 common/DockSwitch.ets 控制）。
 * 依赖 API 26 hms SDK；兼容基线需 >= 6.1.0(23)（barFloatingStyle/hdsMaterial）。
 * 运行时注意：LMR-AL00 缺少 ohos_hmos_hds_tab_pattern，barFloatingStyle 会降级为原生整宽底栏。
 */
@Component
export struct DockHdsNative {
  @Prop @Watch('onActiveTabChanged') activeTab: number = 0;
  onSelect: (id: number) => void = () => {
  };
  @StorageProp('bottomIndicatorHeight') bottomIndicatorHeight: number = 0;
  @StorageProp('dockBlurMode') dockBlurMode: string = 'balanced';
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

  private tabBarOf(item: HdsTabItem): BottomTabBarStyle {
    const sym: TabBarSymbol = {
      normal: new SymbolGlyphModifier(symbolOf(item.icon)).fontColor([Theme.textSecondary]),
      selected: new SymbolGlyphModifier(symbolOf(item.iconSelected)).fontColor([Theme.accent]),
    };
    return BottomTabBarStyle.of(sym, item.label);
  }

  private floatingStyle(): HdsTabsFloatingStyle {
    const style: HdsTabsFloatingStyle = {
      barSideMargin: 12,
      barBottomMargin: Math.max(this.bottomIndicatorHeight, 0),
      systemMaterialEffect: {
        materialType: hdsMaterial.MaterialType.ADAPTIVE,
        materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
      },
      thermoCtrl: true,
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
            FavoritesPage({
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

      TabContent() {
        if (this.visited.indexOf(4) >= 0) {
          Column() {
            ProfilePage({
              onOpen: (r: Route) => {
                this.onOpen(r);
              },
              activeTick: this.activeTickFor(4),
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .tabBar(this.tabBarOf(HDS_TABS[4]))
    }
    .width('100%')
    .height('100%')
    .padding({ bottom: Math.max(this.bottomIndicatorHeight, 0) })
    .barMode(BarMode.Fixed)
    .barFloatingStyle(this.floatingStyle())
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
