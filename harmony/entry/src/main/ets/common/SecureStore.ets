import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';

function toBytes(text: string): Uint8Array {
  const encoder = new util.TextEncoder();
  return encoder.encodeInto(text);
}

function fromBytes(bytes: Uint8Array): string {
  const decoder = util.TextDecoder.create('utf-8');
  return decoder.decodeToString(bytes);
}

/**
 * Secure storage for OAuth tokens / API keys via HarmonyOS Asset Store Kit.
 * Secrets never live in plain Preferences and are never written to the repository or logs.
 */
export class SecureStore {
  static async put(alias: string, secret: string): Promise<boolean> {
    try {
      const removeAttr: asset.AssetMap = new Map();
      removeAttr.set(asset.Tag.ALIAS, toBytes(alias));
      try {
        await asset.remove(removeAttr);
      } catch (e) {
      }
      const attr: asset.AssetMap = new Map();
      attr.set(asset.Tag.ALIAS, toBytes(alias));
      attr.set(asset.Tag.SECRET, toBytes(secret));
      attr.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      await asset.add(attr);
      return true;
    } catch (e) {
      return false;
    }
  }

  static async get(alias: string): Promise<string> {
    try {
      const attr: asset.AssetMap = new Map();
      attr.set(asset.Tag.ALIAS, toBytes(alias));
      attr.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const result: Array<asset.AssetMap> = await asset.query(attr);
      if (result.length === 0) {
        return '';
      }
      const secret = result[0].get(asset.Tag.SECRET) as Uint8Array;
      if (secret === undefined || secret === null) {
        return '';
      }
      return fromBytes(secret);
    } catch (e) {
      return '';
    }
  }

  static async remove(alias: string): Promise<void> {
    try {
      const attr: asset.AssetMap = new Map();
      attr.set(asset.Tag.ALIAS, toBytes(alias));
      await asset.remove(attr);
    } catch (e) {
    }
  }
}
