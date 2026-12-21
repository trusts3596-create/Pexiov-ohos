import { http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { HttpRequestSpec, HttpResponse } from './Types';

/**
 * HTTP execution layer on HarmonyOS (@ohos.net.http).
 * Request construction and response parsing stay in the shared Kotlin layer; this file only
 * transports requests using HarmonyOS system networking (system proxy / TLS / certificate store).
 */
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
