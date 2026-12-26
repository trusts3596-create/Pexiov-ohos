/**
 * Unified icon component backed by HarmonyOS official SymbolGlyph + system symbol resources
 * ($r('sys.symbol.*'), names verified against the local API 26 SDK sysResource table).
 * Monochrome single-layer symbols tinted by the caller so the stroke/fill weight, size and
 * dark/light adaptation stay consistent across the whole app.
 */
import { Radius } from '../common/Radius';

export const ICON_RECOMMEND: string = 'house';
export const ICON_RECOMMEND_FILL: string = 'house_fill';
export const ICON_RANKING: string = 'ranking';
export const ICON_RANKING_FILL: string = 'ranking_fill';
export const ICON_SEARCH: string = 'magnifyingglass';
export const ICON_FAVORITES: string = 'heart';
export const ICON_FAVORITES_FILL: string = 'heart_fill';
export const ICON_PROFILE: string = 'person';
export const ICON_PROFILE_FILL: string = 'person_fill';
export const ICON_BACK: string = 'chevron_backward';
export const ICON_FORWARD: string = 'chevron_forward';
export const ICON_DOWNLOAD: string = 'download';
export const ICON_SETTINGS: string = 'gearshape';
export const ICON_HIDE: string = 'eye_slash';
export const ICON_FILTER: string = 'slider_horizontal_2';
export const ICON_REFRESH: string = 'arrow_clockwise';
export const ICON_CLOSE: string = 'xmark';
export const ICON_EXPAND_LESS: string = 'chevron_up';
export const ICON_EXPAND_MORE: string = 'chevron_down';
export const ICON_PLAY: string = 'play_fill';
export const ICON_THEME_SYSTEM: string = 'circle_lefthalf_inset_filled';
export const ICON_THEME_LIGHT: string = 'sun_max';
export const ICON_THEME_DARK: string = 'moon';

/** Maps an icon key to its official system symbol resource. */
export function symbolOf(name: string): Resource {
  switch (name) {
    case ICON_RECOMMEND:
      return $r('sys.symbol.house');
    case ICON_RECOMMEND_FILL:
      return $r('sys.symbol.house_fill');
    case ICON_RANKING:
      return $r('sys.symbol.ranking');
    case ICON_RANKING_FILL:
      return $r('sys.symbol.ranking_fill');
    case ICON_SEARCH:
      return $r('sys.symbol.magnifyingglass');
    case ICON_FAVORITES:
      return $r('sys.symbol.heart');
    case ICON_FAVORITES_FILL:
      return $r('sys.symbol.heart_fill');
    case ICON_PROFILE:
      return $r('sys.symbol.person');
    case ICON_PROFILE_FILL:
      return $r('sys.symbol.person_fill');
    case ICON_BACK:
      return $r('sys.symbol.chevron_backward');
    case ICON_FORWARD:
      return $r('sys.symbol.chevron_forward');
    case ICON_DOWNLOAD:
      return $r('sys.symbol.download');
    case ICON_SETTINGS:
      return $r('sys.symbol.gearshape');
    case ICON_HIDE:
      return $r('sys.symbol.eye_slash');
    case ICON_FILTER:
      return $r('sys.symbol.slider_horizontal_2');
    case ICON_REFRESH:
      return $r('sys.symbol.arrow_clockwise');
    case ICON_EXPAND_LESS:
      return $r('sys.symbol.chevron_up');
    case ICON_EXPAND_MORE:
      return $r('sys.symbol.chevron_down');
    case ICON_PLAY:
      return $r('sys.symbol.play_fill');
    case ICON_THEME_SYSTEM:
      return $r('sys.symbol.circle_lefthalf_inset_filled');
    case ICON_THEME_LIGHT:
      return $r('sys.symbol.sun_max');
    case ICON_THEME_DARK:
      return $r('sys.symbol.moon');
    default:
      return $r('sys.symbol.xmark');
  }
}

/** Monochrome system symbol tinted by the caller (uniform line weight across the app). */
@Component
export struct Icon {
  @Prop name: string = ICON_CLOSE;
  @Prop iconSize: number = 20;
  @Prop color: ResourceColor = '#99FFFFFF';

  build() {
    SymbolGlyph(symbolOf(this.name))
      .fontSize(this.iconSize)
      .fontColor([this.color])
      .fontWeight(FontWeight.Regular)
  }
}

/** Icon-only tap target with pressed feedback and a disabled state. */
@Component
export struct IconButton {
  @Prop name: string = ICON_CLOSE;
  @Prop iconSize: number = 20;
  @Prop color: ResourceColor = '#99FFFFFF';
  @Prop iconPad: number = 6;
  @Prop isEnabled: boolean = true;
  @State pressed: boolean = false;
  onTap: () => void = () => {
  };

  build() {
    Row() {
      Icon({ name: this.name, iconSize: this.iconSize, color: this.color })
    }
    .padding(this.iconPad)
    .borderRadius(Radius.capsule)
    .opacity(this.pressed ? 0.5 : (this.isEnabled ? 1 : 0.35))
    .onTouch((event: TouchEvent) => {
      if (!this.isEnabled) {
        return;
      }
      if (event.type === TouchType.Down) {
        this.pressed = true;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.pressed = false;
      }
    })
    .onClick(() => {
      if (this.isEnabled) {
        this.onTap();
      }
    })
  }
}
