import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { core, parseTokenResult } from '../common/Bridge';
import { executeRequest } from '../common/Http';
import { SecureStore } from '../common/SecureStore';
import { HttpRequestSpec, TokenResult } from '../common/Types';

const ALIAS_ACCESS: string = 'pexiov.auth.access_token';
const ALIAS_REFRESH: string = 'pexiov.auth.refresh_token';
const ALIAS_AI_KEY: string = 'pexiov.ai.api_key';

function toHex(bytes: Uint8Array): string {
  let out = '';
  for (let i = 0; i < bytes.length; i++) {
    const h = bytes[i].toString(16);
    out += h.length === 1 ? '0' + h : h;
  }
  return out;
}

function md5Hex(text: string): string {
  if (canIUse('SystemCapability.Security.CryptoFramework.MessageDigest')) {
    try {
      // @SuppressWarnings syscap
      const md = cryptoFramework.createMd('MD5');
      const blob: cryptoFramework.DataBlob = { data: new util.TextEncoder().encodeInto(text) };
      md.updateSync(blob);
      return toHex(md.digestSync().data);
    } catch (e) {
      return '';
    }
  }
  return '';
}

function sha256(data: Uint8Array): Uint8Array {
  if (canIUse('SystemCapability.Security.CryptoFramework.MessageDigest')) {
    try {
      // @SuppressWarnings syscap
      const md = cryptoFramework.createMd('SHA256');
      const blob: cryptoFramework.DataBlob = { data: data };
      md.updateSync(blob);
      return md.digestSync().data;
    } catch (e) {
      return new Uint8Array(0);
    }
  }
  return new Uint8Array(0);
}

function base64UrlNoPad(bytes: Uint8Array): string {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
  let out = '';
  let i = 0;
  while (i + 2 < bytes.length) {
    const n = (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2];
    out += alphabet.charAt((n >> 18) & 63) + alphabet.charAt((n >> 12) & 63) +
      alphabet.charAt((n >> 6) & 63) + alphabet.charAt(n & 63);
    i += 3;
  }
  const remain = bytes.length - i;
  if (remain === 1) {
    const n = bytes[i] << 16;
    out += alphabet.charAt((n >> 18) & 63) + alphabet.charAt((n >> 12) & 63);
  } else if (remain === 2) {
    const n = (bytes[i] << 16) | (bytes[i + 1] << 8);
    out += alphabet.charAt((n >> 18) & 63) + alphabet.charAt((n >> 12) & 63) + alphabet.charAt((n >> 6) & 63);
  }
  return out;
}

function asciiBytes(text: string): Uint8Array {
  const bytes = new Uint8Array(text.length);
  for (let i = 0; i < text.length; i++) {
    bytes[i] = text.charCodeAt(i) & 0xff;
  }
  return bytes;
}

/**
 * pixiv OAuth client for HarmonyOS (WebView PKCE + refresh token), ported from upstream AuthManager.
 * Business rules (URL, form fields, headers, response parsing) come from the shared KMP layer;
 * this service owns secure token storage, time hash and request execution.
 */
export class AuthService {
  private static accessToken: string = '';
  private static refreshToken: string = '';
  private static expiresAt: number = 0;
  private static codeVerifier: string = '';
  private static loaded: boolean = false;

  static loggedIn: boolean = false;
  static userId: number = 0;
  static userName: string = '';
  static userAvatar: string = '';
  static isPremium: boolean = false;
  static premiumKnown: boolean = false;

  static async init(): Promise<void> {
    if (AuthService.loaded) {
      return;
    }
    AuthService.loaded = true;
    AuthService.accessToken = await SecureStore.get(ALIAS_ACCESS);
    AuthService.refreshToken = await SecureStore.get(ALIAS_REFRESH);
    AuthService.loggedIn = AuthService.refreshToken.length > 0;
  }

  private static clientTime(): string {
    const iso = new Date().toISOString();
    return iso.substring(0, 19) + '+00:00';
  }

  /** Generate PKCE verifier + login URL. */
  static beginLogin(): string {
    let bytes: Uint8Array = new Uint8Array(48);
    if (canIUse('SystemCapability.Security.CryptoFramework.Rand')) {
      try {
        // @SuppressWarnings syscap
        const random = cryptoFramework.createRandom();
        // @SuppressWarnings syscap
        bytes = random.generateRandomSync(48).data;
      } catch (e) {
      }
    }
    const verifier = base64UrlNoPad(bytes);
    AuthService.codeVerifier = verifier;
    const challenge = base64UrlNoPad(sha256(asciiBytes(verifier)));
    return core().loginUrl(challenge);
  }

  static extractCode(callbackUrl: string): string {
    return core().extractAuthCode(callbackUrl);
  }

  private static async postToken(spec: HttpRequestSpec): Promise<TokenResult | undefined> {
    const response = await executeRequest(spec, 20000);
    if (!response.ok) {
      return undefined;
    }
    const parsed = core().parseResponse('token', response.body, '{"now":' + Date.now() + ',"method":"web"}');
    return parseTokenResult(parsed);
  }

  private static async applyToken(result: TokenResult, method: string): Promise<boolean> {
    AuthService.accessToken = result.accessToken;
    AuthService.refreshToken = result.refreshToken;
    AuthService.expiresAt = result.expiresAt;
    AuthService.userId = result.userId;
    AuthService.userName = result.userName;
    AuthService.userAvatar = result.userAvatar;
    AuthService.loggedIn = true;
    AuthService.isPremium = result.account.premium === 'true';
    AuthService.premiumKnown = result.account.premium === 'true' || result.account.premium === 'false';
    await SecureStore.put(ALIAS_ACCESS, result.accessToken);
    await SecureStore.put(ALIAS_REFRESH, result.refreshToken);
    return method.length >= 0;
  }

  /** Exchange the WebView callback code for tokens. */
  static async exchangeCode(code: string): Promise<boolean> {
    const time = AuthService.clientTime();
    const hash = md5Hex(time + '28c1fdd170a5204386cb1313c7077b34f83e4aaf4aa829ce78c231e05b0bae2c');
    const specJson = core().tokenExchangeRequest(code, AuthService.codeVerifier, time, hash);
    if (specJson.length === 0) {
      return false;
    }
    const spec = JSON.parse(specJson) as HttpRequestSpec;
    const result = await AuthService.postToken(spec);
    if (result === undefined) {
      return false;
    }
    return await AuthService.applyToken(result, 'web');
  }

  /** Login with a user-provided refresh token (fallback when WebView login is unavailable). */
  static async loginWithRefreshToken(token: string): Promise<boolean> {
    const cleaned = token.trim();
    if (cleaned.length === 0) {
      return false;
    }
    const time = AuthService.clientTime();
    const hash = md5Hex(time + '28c1fdd170a5204386cb1313c7077b34f83e4aaf4aa829ce78c231e05b0bae2c');
    const specJson = core().tokenRefreshRequest(cleaned, time, hash);
    if (specJson.length === 0) {
      return false;
    }
    const spec = JSON.parse(specJson) as HttpRequestSpec;
    const result = await AuthService.postToken(spec);
    if (result === undefined) {
      return false;
    }
    return await AuthService.applyToken(result, 'token');
  }

  /** Return a valid access token (refreshing it when close to expiry), or '' when logged out. */
  static async ensureAccessToken(): Promise<string> {
    await AuthService.init();
    if (!AuthService.loggedIn) {
      return '';
    }
    const now = Date.now();
    if (AuthService.accessToken.length > 0 && !core().isTokenExpired(AuthService.expiresAt, now)) {
      return AuthService.accessToken;
    }
    const refresh = AuthService.refreshToken;
    if (refresh.length === 0) {
      return '';
    }
    const time = AuthService.clientTime();
    const hash = md5Hex(time + '28c1fdd170a5204386cb1313c7077b34f83e4aaf4aa829ce78c231e05b0bae2c');
    const specJson = core().tokenRefreshRequest(refresh, time, hash);
    if (specJson.length === 0) {
      return '';
    }
    const spec = JSON.parse(specJson) as HttpRequestSpec;
    const result = await AuthService.postToken(spec);
    if (result === undefined) {
      return '';
    }
    await AuthService.applyToken(result, 'refresh');
    return AuthService.accessToken;
  }

  static async logout(): Promise<void> {
    AuthService.accessToken = '';
    AuthService.refreshToken = '';
    AuthService.expiresAt = 0;
    AuthService.loggedIn = false;
    AuthService.userId = 0;
    AuthService.userName = '';
    AuthService.userAvatar = '';
    AuthService.isPremium = false;
    AuthService.premiumKnown = false;
    await SecureStore.remove(ALIAS_ACCESS);
    await SecureStore.remove(ALIAS_REFRESH);
  }

  // ---- AI key secure storage (same Asset Store, separate alias) ----
  static async saveAiKey(key: string): Promise<void> {
    if (key.length === 0) {
      await SecureStore.remove(ALIAS_AI_KEY);
    } else {
      await SecureStore.put(ALIAS_AI_KEY, key);
    }
  }

  static async loadAiKey(): Promise<string> {
    return await SecureStore.get(ALIAS_AI_KEY);
  }
}
