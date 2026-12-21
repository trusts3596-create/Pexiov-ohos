/** Hidden media HAR tokens backed by official system color / float resources. */
export class HiddenTheme {
  static get bgTop(): Resource {
    return $r('sys.color.ohos_id_color_background');
  }

  static get bgBottom(): Resource {
    return $r('sys.color.ohos_id_color_background');
  }

  static get card(): Resource {
    return $r('sys.color.ohos_id_color_card_bg');
  }

  static get cardBorder(): string {
    return '#00000000';
  }

  static get accent(): Resource {
    return $r('sys.color.ohos_id_color_emphasize');
  }

  static get accentStrong(): Resource {
    return HiddenTheme.accent;
  }

  static get textPrimary(): Resource {
    return $r('sys.color.ohos_id_color_text_primary');
  }

  static get textSecondary(): Resource {
    return $r('sys.color.ohos_id_color_text_secondary');
  }

  static get danger(): Resource {
    return $r('sys.color.ohos_id_color_warning');
  }
}

/** Hidden-media corner radius tokens mirroring main app Radius (official system float resources). */
export class HiddenRadius {
  static get large(): Resource {
    return $r('sys.float.corner_radius_level12');
  }

  static get group(): Resource {
    return $r('sys.float.corner_radius_level10');
  }

  static get medium(): Resource {
    return $r('sys.float.corner_radius_level8');
  }

  static get small(): Resource {
    return $r('sys.float.corner_radius_level6');
  }

  static get badge(): Resource {
    return $r('sys.float.corner_radius_level4');
  }

  static readonly capsule: number = 999;
  static readonly circle: number = 999;
}
