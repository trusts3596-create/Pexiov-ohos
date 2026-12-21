import { http } from '@kit.NetworkKit';
import { MediaItem, MediaSourceConfig, MediaSourceKind, mediaItemKey } from '../model/Models';

/**
 * Pluggable media source interface.
 * The player core never knows about any specific website: every source is implemented as a
 * provider behind this interface, and users only configure addresses they are authorized to use.
 */
export interface MediaSourceProvider {
  kind(): string;
  label(): string;
  /** Parse user input (URL / text / local path) into playable items for this source. */
  parse(input: string, source: MediaSourceConfig): Promise<MediaItem[]>;
  /** Availability check (HTTP HEAD/GET or local file existence). */
  check(source: MediaSourceConfig): Promise<boolean>;
}

export interface SourceCheckResult {
  sourceId: string;
  ok: boolean;
  message: string;
}

export class MediaSourceRegistry {
  private static providers: Map<string, MediaSourceProvider> = new Map<string, MediaSourceProvider>();

  static register(provider: MediaSourceProvider): void {
    MediaSourceRegistry.providers.set(provider.kind(), provider);
  }

  static get(kind: string): MediaSourceProvider | undefined {
    return MediaSourceRegistry.providers.get(kind);
  }

  static kinds(): string[] {
    const out: string[] = [];
  MediaSourceRegistry.providers.forEach((_p: MediaSourceProvider, k: string) => {
      out.push(k);
    });
    return out;
  }

  static parse(kind: string, input: string, source: MediaSourceConfig): Promise<MediaItem[]> {
    const provider = MediaSourceRegistry.get(kind);
    if (provider === undefined) {
      return Promise.resolve([]);
    }
    return provider.parse(input, source);
  }

  static async checkAll(sources: MediaSourceConfig[]): Promise<SourceCheckResult[]> {
    const results: SourceCheckResult[] = [];
    for (const source of sources) {
      const provider = MediaSourceRegistry.get(source.kind);
      if (provider === undefined) {
        results.push({ sourceId: source.id, ok: false, message: '未注册的媒体源类型：' + source.kind });
        continue;
      }
      try {
        const ok = await provider.check(source);
        results.push({ sourceId: source.id, ok: ok, message: ok ? '可用' : '不可达' });
      } catch (e) {
        results.push({ sourceId: source.id, ok: false, message: '检查失败：' + JSON.stringify(e) });
      }
    }
    return results;
  }
}

async function headOrGet(url: string, headers: Record<string, string>): Promise<number> {
  const request = http.createHttp();
  try {
    const options: http.HttpRequestOptions = {
      method: http.RequestMethod.HEAD,
      header: headers,
      connectTimeout: 10000,
      readTimeout: 10000,
      expectDataType: http.HttpDataType.STRING,
    };
    const response = await request.request(url, options);
    return response.responseCode;
  } catch (e) {
    return 0;
  } finally {
    request.destroy();
  }
}

/** Built-in provider for user-supplied direct media links (http/https URL per line). */
export class DirectLinkProvider implements MediaSourceProvider {
  kind(): string {
    return MediaSourceKind.DIRECT;
  }

  label(): string {
    return '直链地址';
  }

  async parse(input: string, source: MediaSourceConfig): Promise<MediaItem[]> {
    const items: MediaItem[] = [];
    const lines = input.split('\n');
    let index = 0;
    for (const rawLine of lines) {
      const line = rawLine.trim();
      if (line.length === 0 || line.startsWith('#')) {
        continue;
      }
      // 支持 "标题|地址" 或纯地址
      let title = '';
      let url = line;
      const sep = line.indexOf('|');
      if (sep > 0) {
        title = line.substring(0, sep).trim();
        url = line.substring(sep + 1).trim();
      }
      if (!url.startsWith('http://') && !url.startsWith('https://') && !url.startsWith('file://')) {
        continue;
      }
      index++;
      if (title.length === 0) {
        const clean = url.split('?')[0];
        const slash = clean.lastIndexOf('/');
        title = slash >= 0 ? clean.substring(slash + 1) : clean;
      }
      items.push({
        id: 'direct_' + index + '_' + Math.floor(Math.random() * 1e6).toString(36),
        title: title,
        sourceId: source.id,
        url: url,
        category: source.category,
        coverUrl: '',
        group: source.name,
        subtitleUrl: '',
      });
    }
    return items;
  }

  async check(source: MediaSourceConfig): Promise<boolean> {
    if (!source.baseUrl.startsWith('http://') && !source.baseUrl.startsWith('https://')) {
      return source.baseUrl.trim().length > 0;
    }
    try {
      const code = await headOrGet(source.baseUrl, source.headers);
      return code >= 200 && code < 400;
    } catch (e) {
      return false;
    }
  }
}

/** Provider for a user-supplied HLS (.m3u8) address. AVPlayer plays HLS natively. */
export class HlsLinkProvider implements MediaSourceProvider {
  kind(): string {
    return MediaSourceKind.M3U8;
  }

  label(): string {
    return 'HLS (m3u8)';
  }

  async parse(input: string, source: MediaSourceConfig): Promise<MediaItem[]> {
    const items: MediaItem[] = [];
    const url = input.trim().length > 0 ? input.trim() : source.baseUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://') && !url.startsWith('file://')) {
      return items;
    }
    items.push({
      id: 'hls_' + Math.floor(Math.random() * 1e6).toString(36),
      title: source.name,
      sourceId: source.id,
      url: url,
      category: source.category,
      coverUrl: '',
      group: source.name,
      subtitleUrl: '',
    });
    return items;
  }

  async check(source: MediaSourceConfig): Promise<boolean> {
    try {
      const code = await headOrGet(source.baseUrl, source.headers);
      return code >= 200 && code < 400;
    } catch (e) {
      return false;
    }
  }
}

/** Provider for local files chosen by the user (file:// URI or sandbox path). */
export class LocalFileProvider implements MediaSourceProvider {
  kind(): string {
    return MediaSourceKind.LOCAL;
  }

  label(): string {
    return '本地文件';
  }

  async parse(input: string, source: MediaSourceConfig): Promise<MediaItem[]> {
    const items: MediaItem[] = [];
    const lines = input.split('\n');
    let index = 0;
    for (const rawLine of lines) {
      const line = rawLine.trim();
      if (line.length === 0) {
        continue;
      }
      let title = '';
      let path = line;
      const sep = line.indexOf('|');
      if (sep > 0) {
        title = line.substring(0, sep).trim();
        path = line.substring(sep + 1).trim();
      }
      index++;
      const url = path.startsWith('file://') ? path : 'file://' + path;
      const parts = path.split('/');
      if (title.length === 0) {
        title = parts.length > 0 ? parts[parts.length - 1] : path;
      }
      items.push({
        id: 'local_' + index + '_' + Math.floor(Math.random() * 1e6).toString(36),
        title: title,
        sourceId: source.id,
        url: url,
        category: source.category,
        coverUrl: '',
        group: source.name,
        subtitleUrl: '',
      });
    }
    return items;
  }

  async check(source: MediaSourceConfig): Promise<boolean> {
    return source.baseUrl.trim().length > 0;
  }
}

let builtinRegistered = false;

export function registerBuiltinMediaSources(): void {
  if (builtinRegistered) {
    return;
  }
  builtinRegistered = true;
  MediaSourceRegistry.register(new DirectLinkProvider());
  MediaSourceRegistry.register(new HlsLinkProvider());
  MediaSourceRegistry.register(new LocalFileProvider());
}

/** Convenience: dedupe helper exposed for playlists. */
export function dedupeItems(items: MediaItem[]): MediaItem[] {
  const seen = new Set<string>();
  const out: MediaItem[] = [];
  items.forEach((item: MediaItem) => {
    const key = mediaItemKey(item);
    if (!seen.has(key)) {
      seen.add(key);
      out.push(item);
    }
  });
  return out;
}
