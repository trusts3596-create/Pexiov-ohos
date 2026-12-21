/**
 * Icons for the isolated hidden-media HAR: HarmonyOS official SymbolGlyph + sys.symbol resources
 * (same symbol set as the main app Icon component; kept local so the HAR never couples to entry).
 */
export const HD_ICON_FAVORITES: string = 'heart';
export const HD_ICON_FAVORITES_FILL: string = 'heart_fill';
export const HD_ICON_CLOSE: string = 'xmark';
export const HD_ICON_BACK: string = 'chevron_backward';

function hdSymbolOf(name: string): Resource {
  switch (name) {
    case HD_ICON_FAVORITES:
      return $r('sys.symbol.heart');
    case HD_ICON_FAVORITES_FILL:
      return $r('sys.symbol.heart_fill');
    case HD_ICON_BACK:
      return $r('sys.symbol.chevron_backward');
    default:
      return $r('sys.symbol.xmark');
  }
}

@Component
export struct HdIcon {
  @Prop name: string = HD_ICON_CLOSE;
  @Prop iconSize: number = 18;
  @Prop color: ResourceColor = '#99FFFFFF';

  build() {
    SymbolGlyph(hdSymbolOf(this.name))
      .fontSize(this.iconSize)
      .fontColor([this.color])
      .fontWeight(FontWeight.Regular)
  }
}
