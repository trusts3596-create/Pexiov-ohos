package com.nexio.pexiov.core

/**
 * Platform abstraction for capabilities that differ between the upstream Android app and the
 * HarmonyOS client. Network, storage, login (WebView) and file access are implemented on the
 * ArkTS side and passed into the shared layer, keeping commonMain free of platform APIs.
 */
interface KeyValueStore {
    fun getString(key: String): String?
    fun putString(key: String, value: String)
    fun remove(key: String)
}

/** In-memory store, used by tests and as a safe default. */
class MemoryKeyValueStore : KeyValueStore {
    private val map = LinkedHashMap<String, String>()
    override fun getString(key: String): String? = map[key]
    override fun putString(key: String, value: String) {
        map[key] = value
    }

    override fun remove(key: String) {
        map.remove(key)
    }
}
