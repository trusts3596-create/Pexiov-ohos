/** Shared liquid-glass style tokens for the hidden media extension (kept independent from main app theme). */
export class HiddenTheme {
  static readonly bgTop: string = '#0F1117';
  static readonly bgBottom: string = '#1A1E2A';
  static readonly card: string = '#22FFFFFF';
  static readonly cardBorder: string = '#33FFFFFF';
  static readonly accent: string = '#8AB4FF';
  static readonly accentStrong: string = '#5B8DEF';
  static readonly textPrimary: string = '#F5F7FA';
  static readonly textSecondary: string = '#B8C0CC';
  static readonly danger: string = '#FF6B6B';
}

/** Global corner-radius tokens for the hidden-media HAR (same scale as main app Radius). */
export class HiddenRadius {
  static readonly capsule: number = 999;
  static readonly large: number = 24;
  static readonly medium: number = 16;
  static readonly small: number = 12;
  static readonly circle: number = 999;
  static readonly badge: number = 8;
}
