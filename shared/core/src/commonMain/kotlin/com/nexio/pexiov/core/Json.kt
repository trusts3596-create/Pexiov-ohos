package com.nexio.pexiov.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * Shared lenient JSON helpers. Upstream parsers used Gson; the shared KMP layer uses
 * kotlinx.serialization JsonElement with the same lenient semantics (missing fields fall back to
 * 0 / empty string, numbers may be encoded as strings).
 */
object PexiovJson {
    val Lenient: Json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        explicitNulls = false
        encodeDefaults = true
    }

    fun parseElement(body: String): JsonElement? =
        runCatching { Lenient.parseToJsonElement(body) }.getOrNull()

    fun parseObject(body: String?): JsonObject? {
        if (body.isNullOrBlank()) return null
        return parseElement(body)?.let { element -> (element as? JsonObject) }
    }
}

fun JsonObject.objOrNull(key: String): JsonObject? =
    (this[key] as? JsonObject)?.takeIf { this[key] != JsonNull }

fun JsonObject.arrayOrNull(key: String): JsonArray? = this[key] as? JsonArray

fun JsonObject.stringOrEmpty(key: String): String {
    val element = this[key] ?: return ""
    if (element == JsonNull) return ""
    return (element as? JsonPrimitive)?.content ?: ""
}

fun JsonObject.intOrZero(key: String): Int = flexIntOr(key, 0)

fun JsonObject.longOrZero(key: String): Long {
    val element = this[key] ?: return 0L
    if (element == JsonNull) return 0L
    val primitive = element as? JsonPrimitive ?: return 0L
    return primitive.content.toLongOrNull() ?: primitive.content.toDoubleOrNull()?.toLong() ?: 0L
}

fun JsonObject.boolOr(default: Boolean, key: String): Boolean {
    val element = this[key] ?: return default
    if (element == JsonNull) return default
    val primitive = element as? JsonPrimitive ?: return default
    return primitive.booleanOrNull ?: when (primitive.content.lowercase()) {
        "true", "1" -> true
        "false", "0" -> false
        else -> default
    }
}

/** Numbers in pixiv responses may be `3` or `"3"`. */
fun JsonObject.flexIntOr(key: String, fallback: Int): Int {
    val element = this[key] ?: return fallback
    if (element == JsonNull) return fallback
    val primitive = element as? JsonPrimitive ?: return fallback
    return primitive.intOrNull ?: primitive.content.toIntOrNull() ?: fallback
}

fun JsonObject.stringList(key: String): List<String> {
    val array = this[key] as? JsonArray ?: return emptyList()
    return array.mapNotNull { element ->
        (element as? JsonPrimitive)?.takeIf { it !is JsonNull }?.content
    }
}

fun JsonObject.intList(key: String): List<Int> =
    (this[key] as? JsonArray)?.mapNotNull { (it as? JsonPrimitive)?.content?.toIntOrNull() } ?: emptyList()

fun jsonArrayOfStrings(values: List<String>): JsonArray = JsonArray(values.map { JsonPrimitive(it) })

fun jsonString(value: String): JsonPrimitive = JsonPrimitive(value)

@Suppress("unused")
fun JsonElement?.asObjectOrNull(): JsonObject? = this as? JsonObject
