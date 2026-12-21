import { image } from '@kit.ImageKit';
import { fetchBytes } from './Http';
import { core } from './Bridge';
import { HttpRequestSpec } from './Types';

/**
 * Minimal in-memory image cache + HarmonyOS ImageKit decoding.
 * pixiv image hosts (i.pximg.net) require a Referer header; the header spec comes from the
 * shared Kotlin layer (PixivRequests.image) so Android and HarmonyOS use identical rules.
 */
export class ImageLoader {
  private static cache: Map<string, image.PixelMap> = new Map<string, image.PixelMap>();
  private static inflight: Map<string, Promise<image.PixelMap | undefined>> = new Map<string, Promise<image.PixelMap | undefined>>();
  private static readonly MAX_ITEMS: number = 90;

  private static imageHeaders(): Record<string, string> {
    const specJson = core().imageRequest('https://i.pximg.net/');
    try {
      const spec = JSON.parse(specJson) as HttpRequestSpec;
      return spec.headers;
    } catch (e) {
      const headers: Record<string, string> = { 'Referer': 'https://www.pixiv.net/' };
      return headers;
    }
  }

  private static trim(): void {
    if (ImageLoader.cache.size <= ImageLoader.MAX_ITEMS) {
      return;
    }
    const keys = ImageLoader.cache.keys();
    const first = keys.next();
    if (!first.done) {
      const key = first.value as string;
      const old = ImageLoader.cache.get(key);
      ImageLoader.cache.delete(key);
      if (old !== undefined) {
        old.release();
      }
    }
  }

  static peek(url: string): image.PixelMap | undefined {
    return ImageLoader.cache.get(url);
  }

  static async load(url: string): Promise<image.PixelMap | undefined> {
    if (url.length === 0) {
      return undefined;
    }
    const cached = ImageLoader.cache.get(url);
    if (cached !== undefined) {
      return cached;
    }
    const running = ImageLoader.inflight.get(url);
    if (running !== undefined) {
      return running;
    }
    const task = ImageLoader.decode(url);
    ImageLoader.inflight.set(url, task);
    try {
      return await task;
    } finally {
      ImageLoader.inflight.delete(url);
    }
  }

  private static async decode(url: string): Promise<image.PixelMap | undefined> {
    const bytes = await fetchBytes(url, ImageLoader.imageHeaders(), 30000);
    if (bytes === undefined || bytes.byteLength === 0) {
      return undefined;
    }
    try {
      const source = image.createImageSource(bytes);
      const pixelMap = await source.createPixelMap();
      await source.release();
      ImageLoader.trim();
      ImageLoader.cache.set(url, pixelMap);
      return pixelMap;
    } catch (e) {
      return undefined;
    }
  }

  static releaseAll(): void {
    ImageLoader.cache.forEach((value: image.PixelMap) => {
      value.release();
    });
    ImageLoader.cache.clear();
  }
}
