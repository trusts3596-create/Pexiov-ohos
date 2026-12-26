import { http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { HttpRequestSpec, HttpResponse } from './Types';

/**
 * HTTP execution layer on HarmonyOS (@ohos.net.http).
 * Request construction and response parsing stay in the shared Kotlin layer; this file only
 * transports requests using HarmonyOS system networking (system proxy / TLS / certificate store).
 *
 * 通道隔离：API（app-api.pixiv.net，`executeRequest`）与图片 CDN（i.pximg.net，`fetchBytesWithStatus`）
 * 走不同的超时/重试策略，互不抢并发；这里不隐藏失败语义，统一用 HttpResponse.ok/status/error 表达。
 */

/** API 通道：GET 的短暂失败（5xx / 超时 / 网络错误）退避后重试一次；4xx 与 POST 不重试。 */
const API_RETRY_BACKOFF_MS: number = 500;
export async function executeRequest(spec: HttpRequestSpec, timeoutMs: number = 20000): Promise<HttpResponse> {
  const request = http.createHttp();
  try {
    const headers: Record<string, string> = {};
    Object.keys(spec.headers).forEach((key: string) => {
      headers[key] = spec.headers[key];
    });
    const method = spec.method.toUpperCase() === 'POST' ? http.RequestMethod.POST : http.RequestMethod.GET;
    if (method === http.RequestMethod.POST) {
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
    }
    const options: http.HttpRequestOptions = {
      method: method,
      header: headers,
      extraData: method === http.RequestMethod.POST ? spec.formBody : undefined,
      connectTimeout: timeoutMs,
      readTimeout: timeoutMs,
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
    };
    const response = await request.request(spec.url, options);
    const body = typeof response.result === 'string' ? response.result : JSON.stringify(response.result);
    return {
      ok: response.responseCode >= 200 && response.responseCode < 300,
      status: response.responseCode,
      body: body,
      error: '',
    };
  } catch (e) {
    const err = e as Error;
    return {
      ok: false,
      status: 0,
      body: '',
      error: err.message !== undefined ? err.message : JSON.stringify(e),
    };
  } finally {
    request.destroy();
  }
}

/** 是否属于「可重试的短暂失败」：5xx / 429 / 无状态（网络错误或超时）。4xx 其余不重试。 */
function isTransient(response: HttpResponse): boolean {
  if (response.ok) {
    return false;
  }
  if (response.status === 0) {
    return true;
  }
  return response.status >= 500 || response.status === 429;
}

/**
 * 带弱网保护的 API 请求：GET 遇短暂失败按 500ms 退避重试一次；POST 不重试（避免重复提交）。
 * 重试只在同一 spec 上重放（无副作用），并把最后一次的结果原样返回给调用方。
 */
export async function executeRequestWithRetry(spec: HttpRequestSpec, timeoutMs: number = 20000): Promise<HttpResponse> {
  const isGet = spec.method.toUpperCase() !== 'POST';
  let response = await executeRequest(spec, timeoutMs);
  if (!isGet || !isTransient(response)) {
    return response;
  }
  await new Promise<void>((resolve: () => void) => {
    setTimeout(() => resolve(), API_RETRY_BACKOFF_MS);
  });
  response = await executeRequest(spec, timeoutMs);
  return response;
}

/** POST a raw JSON body (used by the AI translation service). */
export async function postJson(url: string, headers: Record<string, string>, jsonBody: string, timeoutMs: number = 30000): Promise<HttpResponse> {
  const request = http.createHttp();
  try {
    const merged: Record<string, string> = {};
    Object.keys(headers).forEach((key: string) => {
      merged[key] = headers[key];
    });
    merged['Content-Type'] = 'application/json';
    const options: http.HttpRequestOptions = {
      method: http.RequestMethod.POST,
      header: merged,
      extraData: jsonBody,
      connectTimeout: timeoutMs,
      readTimeout: timeoutMs,
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
    };
    const response = await request.request(url, options);
    const body = typeof response.result === 'string' ? response.result : JSON.stringify(response.result);
    return {
      ok: response.responseCode >= 200 && response.responseCode < 300,
      status: response.responseCode,
      body: body,
      error: '',
    };
  } catch (e) {
    const err = e as Error;
    return { ok: false, status: 0, body: '', error: err.message !== undefined ? err.message : JSON.stringify(e) };
  } finally {
    request.destroy();
  }
}

/** Binary fetch outcome with the HTTP status (needed for jpg→png→gif candidate fallback). */
export interface FetchOutcome {
  status: number;
  bytes: ArrayBuffer | undefined;
  error: string;
}

/** Fetch binary content (images) with custom headers and report the HTTP status. */
export async function fetchBytesWithStatus(url: string, headers: Record<string, string>, timeoutMs: number = 30000): Promise<FetchOutcome> {
  const request = http.createHttp();
  try {
    const options: http.HttpRequestOptions = {
      method: http.RequestMethod.GET,
      header: headers,
      connectTimeout: timeoutMs,
      readTimeout: timeoutMs,
      expectDataType: http.HttpDataType.ARRAY_BUFFER,
      usingCache: false,
    };
    const response = await request.request(url, options);
    if (response.responseCode < 200 || response.responseCode >= 300) {
      return { status: response.responseCode, bytes: undefined, error: 'HTTP ' + response.responseCode };
    }
    return { status: response.responseCode, bytes: response.result as ArrayBuffer, error: '' };
  } catch (e) {
    const err = e as Error;
    return { status: 0, bytes: undefined, error: err.message !== undefined ? err.message : JSON.stringify(e) };
  } finally {
    request.destroy();
  }
}

/** Fetch binary content (images) with custom headers; returns ArrayBuffer (empty on failure). */
export async function fetchBytes(url: string, headers: Record<string, string>, timeoutMs: number = 30000): Promise<ArrayBuffer | undefined> {
  const outcome = await fetchBytesWithStatus(url, headers, timeoutMs);
  return outcome.bytes;
}

/** Download a file to a local path. Returns true on success. */
export async function downloadToFile(url: string, headers: Record<string, string>, filePath: string, timeoutMs: number = 60000): Promise<boolean> {
  const bytes = await fetchBytes(url, headers, timeoutMs);
  if (bytes === undefined || bytes.byteLength === 0) {
    return false;
  }
  try {
    const file = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    fs.writeSync(file.fd, bytes);
    fs.closeSync(file);
    return true;
  } catch (e) {
    return false;
  }
}
