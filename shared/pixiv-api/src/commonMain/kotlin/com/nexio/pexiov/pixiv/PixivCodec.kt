package com.nexio.pexiov.pixiv

import com.nexio.pexiov.models.Illust
import com.nexio.pexiov.models.Novel
import com.nexio.pexiov.models.PixivUser
import com.nexio.pexiov.models.RecommendedTag
import com.nexio.pexiov.models.TagInfo
import com.nexio.pexiov.models.UserProfile
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import kotlinx.serialization.json.putJsonObject

/**
 * Encodes shared models to JSON strings at the Kotlin -> ArkTS boundary.
 * The FFI boundary stays on plain strings so type mapping constraints of akinterop do not leak
 * into the business layer, and ArkTS can JSON.parse into its own interfaces.
 */
object PixivCodec {

    fun illustToJson(illust: Illust): JsonObject = buildJsonObject {
        put("rank", illust.rank)
        put("id", illust.id)
        put("title", illust.title)
        put("userName", illust.userName)
        put("userId", illust.userId)
        putJsonArray("tags") { illust.tags.forEach { add(JsonPrimitive(it)) } }
        put("width", illust.width)
        put("height", illust.height)
        put("viewCount", illust.viewCount)
        put("thumbUrl", illust.thumbUrl)
        put("bookmarkCount", illust.bookmarkCount)
        put("type", illust.type)
        put("pageCount", illust.pageCount)
        put("likeCount", illust.likeCount)
        put("createDate", illust.createDate)
        put("xRestrict", illust.xRestrict)
        put("aiType", illust.aiType)
        put("comment", illust.comment)
        put("seriesId", illust.seriesId)
        put("seriesTitle", illust.seriesTitle)
        put("seriesOrder", illust.seriesOrder)
        put("seriesPrevId", illust.seriesPrevId)
        put("seriesNextId", illust.seriesNextId)
        put("typeLabel", illust.typeLabel)
        put("coverUrl", illust.coverUrl)
        put("masterUrl", illust.masterUrl)
        put("ratingLabel", illust.ratingLabel)
        put("pageLabel", illust.pageLabel)
        put("createDateLabel", illust.createDateLabel)
        put("isManga", illust.isManga)
        put("isUgoira", illust.isUgoira)
        putJsonArray("pageUrls") { illust.pageUrls.forEach { add(JsonPrimitive(it)) } }
        putJsonObject("tagTranslations") {
            illust.tagTranslations.forEach { (k, v) -> put(k, v) }
        }
    }

    fun illustsJson(list: List<Illust>): String = JsonArray(list.map { illustToJson(it) }).toString()

    fun batchJson(items: List<Illust>, nextUrl: String?): String = buildJsonObject {
        putJsonArray("items") { items.forEach { add(illustToJson(it)) } }
        if (nextUrl == null) put("nextUrl", JsonNull) else put("nextUrl", nextUrl)
    }.toString()

    fun novelToJson(novel: Novel): JsonObject = buildJsonObject {
        put("id", novel.id)
        put("title", novel.title)
        put("userName", novel.userName)
        put("userId", novel.userId)
        put("description", novel.description)
        putJsonArray("tags") { novel.tags.forEach { add(JsonPrimitive(it)) } }
        put("textCount", novel.textCount)
        put("bookmarkCount", novel.bookmarkCount)
        put("coverUrl", novel.coverUrl)
        put("createDate", novel.createDate)
        put("isOriginal", novel.isOriginal)
        put("seriesId", novel.seriesId ?: 0L)
        put("seriesTitle", novel.seriesTitle.orEmpty())
        put("seriesOrder", novel.seriesOrder ?: 0)
        put("content", novel.content)
        put("characterCount", novel.characterCount)
        put("readingTime", novel.readingTime)
        put("viewCount", novel.viewCount)
        put("charLabel", novel.charLabel)
        put("readMinutes", novel.readMinutes)
    }

    fun novelsJson(list: List<Novel>): String = JsonArray(list.map { novelToJson(it) }).toString()

    fun novelJson(novel: Novel?): String = novel?.let { novelToJson(it).toString() } ?: "null"

    fun userToJson(user: PixivUser): JsonObject = buildJsonObject {
        put("userId", user.userId)
        put("name", user.name)
        put("avatarUrl", user.avatarUrl)
        put("profileUrl", user.profileUrl)
    }

    fun usersJson(list: List<PixivUser>): String = JsonArray(list.map { userToJson(it) }).toString()

    fun profileJson(profile: UserProfile?): String = profile?.let {
        buildJsonObject {
            put("userId", it.userId)
            put("name", it.name)
            put("avatarUrl", it.avatarUrl)
            put("comment", it.comment)
            put("isFollowed", it.isFollowed)
            put("following", it.following)
            put("illustCount", it.illustCount)
        }.toString()
    } ?: "null"

    fun tagInfoJson(info: TagInfo?): String = info?.let {
        buildJsonObject {
            put("tag", it.tag)
            put("abstract", it.abstract)
            put("coverUrl", it.coverUrl)
            put("hasPixpedia", it.hasPixpedia)
            put("translation", it.translation)
            put("yomigana", it.yomigana)
            put("romaji", it.romaji)
            put("description", it.description)
            putJsonArray("siblings") { it.siblings.forEach { s -> add(JsonPrimitive(s)) } }
            putJsonArray("children") { it.children.forEach { s -> add(JsonPrimitive(s)) } }
            put("parentTag", it.parentTag)
            put("translationLang", it.translationLang)
        }.toString()
    } ?: "null"

    fun recommendedTagsJson(list: List<RecommendedTag>): String = JsonArray(list.map {
        buildJsonObject {
            put("tag", it.tag)
            put("thumbUrl", it.thumbUrl)
            put("bookmarkCount", it.bookmarkCount)
        }
    }).toString()

    fun stringListJson(list: List<String>): String = JsonArray(list.map { JsonPrimitive(it) }).toString()

    fun toElement(value: Any?): JsonElement = when (value) {
        null -> JsonNull
        is String -> JsonPrimitive(value)
        is Number -> JsonPrimitive(value)
        is Boolean -> JsonPrimitive(value)
        else -> JsonPrimitive(value.toString())
    }
}
