import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/** Main-app preference files. Hidden media uses its own isolated file inside the hidden_media HAR. */
export const PREFS_SETTINGS: string = 'pexiov_settings';
export const PREFS_AUTH: string = 'pexiov_auth';
export const PREFS_LIBRARY: string = 'pexiov_library';

/**
 * Think of this as a tiny key-value facade over HarmonyOS Preferences, mirroring the role of
 * Android SharedPreferences in upstream Pexiov.
 */
export class Prefs {
  private static store: preferences.Preferences | undefined = undefined;

  static async init(context: common.Context, name: string = PREFS_SETTINGS): Promise<void> {
    if (Prefs.store === undefined) {
      Prefs.store = await preferences.getPreferences(context, name);
    }
  }

  static async getString(key: string, def: string): Promise<string> {
    if (Prefs.store === undefined) {
      return def;
    }
    const v = await Prefs.store.get(key, def) as string;
    return v === undefined || v === null ? def : v;
  }

  static async putString(key: string, value: string): Promise<void> {
    if (Prefs.store === undefined) {
      return;
    }
    await Prefs.store.put(key, value);
    await Prefs.store.flush();
  }

  static async getBool(key: string, def: boolean): Promise<boolean> {
    if (Prefs.store === undefined) {
      return def;
    }
    const v = await Prefs.store.get(key, def) as boolean;
    return v === undefined || v === null ? def : v;
  }

  static async putBool(key: string, value: boolean): Promise<void> {
    if (Prefs.store === undefined) {
      return;
    }
    await Prefs.store.put(key, value);
    await Prefs.store.flush();
  }

  static async getInt(key: string, def: number): Promise<number> {
    if (Prefs.store === undefined) {
      return def;
    }
    const v = await Prefs.store.get(key, def) as number;
    return v === undefined || v === null ? def : v;
  }

  static async putInt(key: string, value: number): Promise<void> {
    if (Prefs.store === undefined) {
      return;
    }
    await Prefs.store.put(key, value);
    await Prefs.store.flush();
  }

  static async remove(key: string): Promise<void> {
    if (Prefs.store === undefined) {
      return;
    }
    await Prefs.store.delete(key);
    await Prefs.store.flush();
  }
}
