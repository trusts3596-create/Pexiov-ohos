import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { core, parseJson } from '../common/Bridge';
import { fetchBytesWithStatus } from '../common/Http';
import { Prefs } from '../common/Prefs';
import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { DownloadPageInfo, DownloadRequestItem, HttpRequestSpec, Illust } from '../common/Types';

const KEY_DOWNLOAD_STATE: string = 'download_state_json';

export interface DownloadPageRow {
  key: string;
  id: number;
  index: number;
  title: string;
  url: string;
  base: string;
  dir: string;
  saved: boolean;
  failure: string | null;
  pendingUri: string | null;
}

export interface DownloadStateView {
  version: number;
  paused: boolean;
  pages: DownloadPageRow[];
  waiting: number;
  savedCount: number;
  failedCount: number;
}

/**
 * Download queue manager: task state machine and naming rules come from the shared KMP
 * download module (DownloadStore / SaveFileName); this service only performs file I/O.
 *
 * Files are written atomically to the app sandbox `files/Downloads/Pexiov/...` and then exported
 * to the system album (Pictures/Pexiov) via MediaLibraryKit when available.
 */
export class DownloadManager {
  private static context: common.UIAbilityContext | undefined = undefined;
  private static stateJson: string = '{"version":1,"paused":false,"pages":[]}';
  private static running: boolean = false;
  private static listeners: Array<() => void> = [];

  static onChange(listener: () => void): void {
    DownloadManager.listeners.push(listener);
  }

  private static notify(): void {
    DownloadManager.listeners.forEach((fn: () => void) => {
      fn();
    });
  }

  static async init(context: common.UIAbilityContext): Promise<void> {
    DownloadManager.context = context;
    DownloadManager.stateJson = await Prefs.getString(KEY_DOWNLOAD_STATE, DownloadManager.stateJson);
  }

  private static async persist(): Promise<void> {
    await Prefs.putString(KEY_DOWNLOAD_STATE, DownloadManager.stateJson);
    DownloadManager.notify();
  }

  private static paddedPage(index: number): string {
    return index < 10 ? '0' + index : '' + index;
  }

  static view(): DownloadStateView {
    const parsed = parseJson<DownloadStateView>(DownloadManager.stateJson, {
      version: 1,
      paused: false,
      pages: [],
      waiting: 0,
      savedCount: 0,
      failedCount: 0,
    });
    const pages = Array.isArray(parsed.pages) ? parsed.pages : [];
    const view: DownloadStateView = {
      version: 1,
      paused: parsed.paused === true,
      pages: pages,
      waiting: pages.filter((p: DownloadPageRow) => !p.saved && (p.failure === null || p.failure === undefined || p.failure.length === 0)).length,
      savedCount: pages.filter((p: DownloadPageRow) => p.saved === true).length,
      failedCount: pages.filter((p: DownloadPageRow) => p.failure !== null && p.failure !== undefined && p.failure.length > 0).length,
    };
    return view;
  }

  /** Enqueue all original pages of an illust (or a specific page range). */
  static async enqueueIllust(illust: Illust, pageIndexes: number[]): Promise<number> {
    const state = AppState.get();
    const requests: DownloadRequestItem[] = [];
    pageIndexes.forEach((index: number) => {
      if (index < 0 || index >= illust.pageUrls.length) {
        return;
      }
      const base = core().saveFileNameBase(illust.title, illust.userName, illust.id, index, state.downloadRenamed) +
        '_p' + DownloadManager.paddedPage(index);
      const dir = 'Pexiov/' + core().saveImageSubDir(illust.type, state.downloadByType);
      const item: DownloadRequestItem = {
        id: illust.id,
        index: index,
        title: illust.title,
        url: illust.pageUrls[index],
        base: base,
        dir: dir,
      };
      requests.push(item);
    });
    if (requests.length === 0) {
      return 0;
    }
    const before = DownloadManager.view().pages.length;
    DownloadManager.stateJson = core().downloadEnqueue(DownloadManager.stateJson, JSON.stringify(requests));
    await DownloadManager.persist();
    DownloadManager.run();
    return DownloadManager.view().pages.length - before;
  }

  static async setPaused(paused: boolean): Promise<void> {
    DownloadManager.stateJson = core().downloadSetPaused(DownloadManager.stateJson, paused);
    await DownloadManager.persist();
    if (!paused) {
      DownloadManager.run();
    }
  }

  static async retry(key: string): Promise<void> {
    DownloadManager.stateJson = core().downloadRetry(DownloadManager.stateJson, key);
    await DownloadManager.persist();
    DownloadManager.run();
  }

  static async retryAll(): Promise<void> {
    DownloadManager.stateJson = core().downloadRetry(DownloadManager.stateJson, '');
    await DownloadManager.persist();
    DownloadManager.run();
  }

  static async clearCompleted(): Promise<void> {
    DownloadManager.stateJson = core().downloadClearCompleted(DownloadManager.stateJson);
    await DownloadManager.persist();
  }

  private static async markPage(key: string, saved: boolean, failure: string): Promise<void> {
    DownloadManager.stateJson = core().downloadMarkPage(DownloadManager.stateJson, key, saved, failure);
    await DownloadManager.persist();
  }

  private static extensionOf(url: string): string {
    const clean = url.split('?')[0];
    const dot = clean.lastIndexOf('.');
    if (dot < 0 || dot < clean.length - 4 || dot > clean.length - 2) {
      return 'jpg';
    }
    return clean.substring(dot + 1).toLowerCase();
  }

  private static async exportToAlbum(path: string, fileName: string): Promise<string> {
    if (DownloadManager.context === undefined) {
      return '';
    }
    try {
      const helper = photoAccessHelper.getPhotoAccessHelper(DownloadManager.context);
      // WRITE_IMAGEVIDEO is a restricted (ACL) permission and is intentionally not requested;
      // if the grant is absent createAsset throws and the caller keeps the sandbox copy.
      // @SuppressWarnings permission
      const uri = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, fileName);
      const dst = fs.openSync(uri, fs.OpenMode.READ_WRITE);
      const src = fs.openSync(path, fs.OpenMode.READ_ONLY);
      const buf = new ArrayBuffer(64 * 1024);
      while (true) {
        const read = fs.readSync(src.fd, buf);
        if (read <= 0) {
          break;
        }
        fs.writeSync(dst.fd, buf, { offset: 0, length: read });
      }
      fs.closeSync(src);
      fs.closeSync(dst);
      return uri;
    } catch (e) {
      return '';
    }
  }

  private static writeFile(path: string, bytes: ArrayBuffer): boolean {
    try {
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, bytes);
      } finally {
        fs.closeSync(file);
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  /** Process waiting tasks sequentially until queue is empty or paused. */
  static async run(): Promise<void> {
    if (DownloadManager.running || DownloadManager.context === undefined) {
      return;
    }
    DownloadManager.running = true;
    try {
      while (true) {
        const view = DownloadManager.view();
        if (view.paused) {
          break;
        }
        const key = core().downloadNextWaitingKey(DownloadManager.stateJson);
        if (key.length === 0) {
          break;
        }
        const infoText = core().downloadPageInfo(DownloadManager.stateJson, key);
        const info = parseJson<DownloadPageInfo>(infoText, { key: '', url: '', dir: '', base: '', index: 0 });
        if (info.url.length === 0) {
          await DownloadManager.markPage(key, false, I18n.t('downloads_task_missing', '任务信息缺失'));
          continue;
        }
        const workDir = DownloadManager.context.filesDir + '/Downloads/' + info.dir;
        try {
          fs.mkdirSync(workDir, true);
        } catch (e) {
        }
        // Original image candidates in jpg → png → gif order; a wrong extension answers 403/404,
        // so only those two statuses continue to the next candidate (upstream ImageSaver semantics).
        let candidates = parseJson<string[]>(core().originalImageCandidates(info.url, info.index), []);
        if (candidates.length === 0) {
          candidates = [info.url];
        }
        let saved = false;
        let lastFailure = I18n.t('downloads_no_original_url', '没有可用的原图地址');
        for (let i = 0; i < candidates.length; i++) {
          const candidate = candidates[i];
          const fileName = info.base + '.' + DownloadManager.extensionOf(candidate);
          const path = workDir + '/' + fileName;
          let headers: Record<string, string> = {};
          try {
            const spec = JSON.parse(core().imageRequest(candidate)) as HttpRequestSpec;
            headers = spec.headers;
          } catch (e) {
          }
          const outcome = await fetchBytesWithStatus(candidate, headers, 90000);
          if (outcome.bytes !== undefined && outcome.bytes.byteLength > 0) {
            if (!DownloadManager.writeFile(path, outcome.bytes)) {
              lastFailure = I18n.t('downloads_sandbox_write_failed', '写入沙箱失败');
              break;
            }
            const uri = await DownloadManager.exportToAlbum(path, fileName);
            await DownloadManager.markPage(key, true, uri.length > 0 ? '' : I18n.t('downloads_saved_sandbox_only', '已存沙箱，未能写入相册'));
            saved = true;
            break;
          }
          lastFailure = outcome.status > 0 ? 'HTTP ' + outcome.status : (outcome.error.length > 0 ? outcome.error : I18n.t('downloads_network_failed', '网络失败或地址不可达'));
          if (outcome.status !== 403 && outcome.status !== 404) {
            break;
          }
        }
        if (!saved) {
          await DownloadManager.markPage(key, false, lastFailure);
        }
      }
    } finally {
      DownloadManager.running = false;
      DownloadManager.notify();
    }
  }
}
