/**
 * infra/FeatureSlots.ets — 填空接入模板与扩展位登记（后续改/加功能只填这里）。
 */
export interface FeatureSlot {
  /** 必填：对应 string.json / 共享词条命名空间。 */
  i18nNamespace: string;
  /** 可选：预填接口标识（自动走本地约束校验）。 */
  prefillProviderId: string;
  /** 可选：仅 For you 等场景开启辅助显隐/高亮。 */
  gripEnabled: boolean;
  /** 'system-only' | 'all'（仅 Profile 右上角三态开关）。 */
  themeModeSupport: string;
  /** 必填：'thumb' | 'detail' | 'original'。 */
  mediaTier: string;
  /** 默认 true：弱网/超时走缓存兜底。 */
  allowFallbackCache: boolean;
}

// [FILL_TEMPLATE]
export const FEATURE_SLOT: FeatureSlot = {
  i18nNamespace: '',
  prefillProviderId: '',
  gripEnabled: false,
  themeModeSupport: 'all',
  mediaTier: 'thumb',
  allowFallbackCache: true,
};

/** 已登记的扩展位（新增功能在此追加，不散落硬编码）。 */
export const FEATURE_SLOTS: FeatureSlot[] = [
  {
    i18nNamespace: 'pexiov.recommend',
    prefillProviderId: '',
    gripEnabled: true,
    themeModeSupport: 'all',
    mediaTier: 'thumb',
    allowFallbackCache: true,
  },
  {
    i18nNamespace: 'pexiov.search',
    prefillProviderId: 'search-keywords',
    gripEnabled: false,
    themeModeSupport: 'all',
    mediaTier: 'thumb',
    allowFallbackCache: true,
  },
  {
    i18nNamespace: 'pexiov.profile.theme',
    prefillProviderId: 'theme-mode-labels',
    gripEnabled: false,
    themeModeSupport: 'all',
    mediaTier: 'thumb',
    allowFallbackCache: true,
  },
  {
    i18nNamespace: 'pexiov.detail',
    prefillProviderId: '',
    gripEnabled: false,
    themeModeSupport: 'all',
    mediaTier: 'detail',
    allowFallbackCache: true,
  },
];