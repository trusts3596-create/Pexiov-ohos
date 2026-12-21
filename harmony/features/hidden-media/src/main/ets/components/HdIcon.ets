/**
 * Icons for the isolated hidden-media HAR. Same upstream-converted SVG assets as the main app
 * (see docs/icon-sources.md); kept local so the HAR never couples to entry's components.
 */
export const HD_ICON_FAVORITES: string = 'ic_favorites';
export const HD_ICON_FAVORITES_FILL: string = 'ic_favorites_fill';
export const HD_ICON_CLOSE: string = 'ic_close';
export const HD_ICON_BACK: string = 'ic_chevron_backward';

@Component
export struct HdIcon {
  @Prop name: string = HD_ICON_CLOSE;
  @Prop iconSize: number = 18;
  @Prop color: string = '#B8C0CC';

  build() {
    Image($rawfile('icons/' + this.name + '.svg'))
      .width(this.iconSize)
      .height(this.iconSize)
      .objectFit(ImageFit.Contain)
      .fillColor(this.color)
      .draggable(false)
  }
}
