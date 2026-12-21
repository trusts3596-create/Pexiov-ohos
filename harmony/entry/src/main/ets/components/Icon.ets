import { Radius } from '../common/Radius';
/**
 * Unified icon names. Every icon is converted from the upstream Android Pexiov app's own icon
 * definitions (NexioUI Compose ImageVector files, see docs/icon-sources.md for the exact upstream
 * file of each one) and stored as SVG under resources/rawfile/icons/.
 */
export const ICON_RECOMMEND: string = 'ic_promotions';
export const ICON_RANKING: string = 'ic_sort';
export const ICON_SEARCH: string = 'ic_search';
export const ICON_FAVORITES: string = 'ic_favorites';
export const ICON_FAVORITES_FILL: string = 'ic_favorites_fill';
export const ICON_PROFILE: string = 'ic_contacts_circle';
export const ICON_BACK: string = 'ic_chevron_backward';
export const ICON_FORWARD: string = 'ic_chevron_forward';
export const ICON_DOWNLOAD: string = 'ic_download';
export const ICON_SETTINGS: string = 'ic_settings';
export const ICON_HIDE: string = 'ic_hide';
export const ICON_FILTER: string = 'ic_filter';
export const ICON_REFRESH: string = 'ic_refresh';
export const ICON_CLOSE: string = 'ic_close';
export const ICON_EXPAND_LESS: string = 'ic_expand_less';
export const ICON_EXPAND_MORE: string = 'ic_expand_more';
export const ICON_PLAY: string = 'ic_play';

/** Upstream source traceability: icon name -> upstream definition file in HaoZai000/NexioUI@0.1.11. */
export function upstreamIconSource(name: string): string {
  const base = 'NexioUI/nexioui/src/commonMain/kotlin/com/haooz/nexioui/icon/';
  if (name === ICON_SEARCH) {
    return base + 'basic/Search.kt (NexioIcons.Basic.Search)';
  }
  const map: Map<string, string> = new Map<string, string>();
  map.set(ICON_RECOMMEND, 'extended/Promotions.kt (NexioIcons.Regular.Promotions)');
  map.set(ICON_RANKING, 'extended/Sort.kt (NexioIcons.Regular.Sort)');
  map.set(ICON_FAVORITES, 'extended/Favorites.kt (NexioIcons.Regular.Favorites)');
  map.set(ICON_FAVORITES_FILL, 'extended/FavoritesFill.kt (NexioIcons.Regular.FavoritesFill)');
  map.set(ICON_PROFILE, 'extended/ContactsCircle.kt (NexioIcons.Regular.ContactsCircle)');
  map.set(ICON_BACK, 'extended/ChevronBackward.kt (NexioIcons.Regular.ChevronBackward)');
  map.set(ICON_FORWARD, 'extended/ChevronForward.kt (NexioIcons.Regular.ChevronForward)');
  map.set(ICON_DOWNLOAD, 'extended/Download.kt (NexioIcons.Regular.Download)');
  map.set(ICON_SETTINGS, 'extended/Settings.kt (NexioIcons.Regular.Settings)');
  map.set(ICON_HIDE, 'extended/Hide.kt (NexioIcons.Regular.Hide)');
  map.set(ICON_FILTER, 'extended/Filter.kt (NexioIcons.Regular.Filter)');
  map.set(ICON_REFRESH, 'extended/Refresh.kt (NexioIcons.Regular.Refresh)');
  map.set(ICON_CLOSE, 'extended/Close.kt (NexioIcons.Regular.Close)');
  map.set(ICON_EXPAND_LESS, 'extended/ExpandLess.kt (NexioIcons.Regular.ExpandLess)');
  map.set(ICON_EXPAND_MORE, 'extended/ExpandMore.kt (NexioIcons.Regular.ExpandMore)');
  map.set(ICON_PLAY, 'extended/Play.kt (NexioIcons.Regular.Play)');
  const found = map.get(name);
  return found === undefined ? '' : base + found;
}

/** Vector icon rendered from resources/rawfile/icons/<name>.svg, tinted via Image.fillColor. */
@Component
export struct Icon {
  @Prop name: string = ICON_CLOSE;
  @Prop iconSize: number = 20;
  @Prop color: string = '#B4BDCC';

  build() {
    Image($rawfile('icons/' + this.name + '.svg'))
      .width(this.iconSize)
      .height(this.iconSize)
      .objectFit(ImageFit.Contain)
      .fillColor(this.color)
      .draggable(false)
  }
}

/** Icon-only tap target with pressed feedback and a disabled state (upstream FlatIconButton parity). */
@Component
export struct IconButton {
  @Prop name: string = ICON_CLOSE;
  @Prop iconSize: number = 20;
  @Prop color: string = '#B4BDCC';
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
    .borderRadius(Radius.circle)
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

/** Standard "‹ 返回" header action with the upstream ChevronBackward icon. */
@Component
export struct BackAction {
  onTap: () => void = () => {
  };

  build() {
    Row({ space: 2 }) {
      Icon({ name: ICON_BACK, iconSize: 18, color: '#8AB4FF' })
      Text('返回')
        .fontSize(16)
        .fontColor('#8AB4FF')
    }
    .padding({ left: 2, right: 8, top: 6, bottom: 6 })
    .opacity(1)
    .onClick(() => {
      this.onTap();
    })
  }
}
