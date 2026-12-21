package com.nexio.pexiov.repository

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.arrayOrNull
import com.nexio.pexiov.core.objOrNull
import com.nexio.pexiov.core.stringOrEmpty
import com.nexio.pexiov.models.Illust
import com.nexio.pexiov.models.MuteRules
import com.nexio.pexiov.pixiv.ContentFilter
import com.nexio.pexiov.pixiv.ContentSettings
import com.nexio.pexiov.pixiv.MuteCodec
import com.nexio.pexiov.pixiv.NovelParsers
import com.nexio.pexiov.pixiv.PixivAuth
import com.nexio.pexiov.pixiv.PixivCodec
import com.nexio.pexiov.pixiv.PixivParsers
import com.nexio.pexiov.pixiv.SearchQuery
import com.nexio.pexiov.pixiv.SearchRules
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray

/**
 * Response parsing dispatch shared by the ArkTS network layer.
 * Every function takes the raw response body (string) and returns JSON strings, so the ArkTS side
 * never needs to know pixiv response shapes.
 */
object PixivResponses {

    /**
     * @param op operation id, e.g. "ranking", "recommended", "search", "search_users",
     *           "following", "related", "trending_tags", "illust_detail", "user_info",
     *           "user_works", "tag_info", "novel_search", "novel_detail", "bookmark_works",
     *           "follow_detail", "account_info", "token"
     * @param body raw HTTP response text
     * @param argsJson optional JSON args (locale / fallback tag / now / method)
     */
    fun parse(op: String, body: String, argsJson: String = "{}"): String {
        val args = PexiovJson.parseObject(argsJson) ?: JsonObject(emptyMap())
        return when (op) {
            "ranking", "ranking_r18" -> PixivCodec.illustsJson(PixivParsers.parseRankingWeb(body).ifEmpty { PixivParsers.parseAppRanking(body) })
            "recommended", "search_app" -> {
                val batch = PixivParsers.parseAppSearchBatch(body)
                PixivCodec.batchJson(batch.items, batch.nextUrl)
            }
            "search" -> parseSearch(body)
            "search_users" -> PixivCodec.usersJson(PixivParsers.parseUserPreviews(body))
            "following" -> PixivCodec.usersJson(PixivParsers.parseFollowingUsers(body))
            "related" -> PixivCodec.illustsJson(PixivParsers.parseAppRanking(body))
            "trending_tags" -> PixivCodec.stringListJson(PixivParsers.parseTrendingTags(body))
            "illust_detail" -> PixivParsers.parseWebIllust(body)?.let { PixivCodec.illustToJson(it).toString() } ?: "null"
            "user_info" -> PixivCodec.profileJson(PixivParsers.parseUserProfile(body))
            "user_avatar" -> JsonPrimitive(PixivParsers.parseUserAvatar(body)).toString()
            "user_works" -> PixivCodec.illustsJson(PixivParsers.parseUserWorks(body, args.intArg("limit", 12)))
            "user_work_ids" -> PixivCodec.stringListJson(parseUserWorkIds(body))
            "tag_info" -> PixivCodec.tagInfoJson(
                PixivParsers.parseTagInfo(
                    body = body,
                    fallbackTag = args.stringOrEmpty("tag"),
                    language = args.stringOrEmpty("language").ifBlank { "zh" },
                    country = args.stringOrEmpty("country"),
                ),
            )
            "novel_search" -> PixivCodec.novelsJson(NovelParsers.parseSearch(body))
            "novel_detail" -> PixivCodec.novelJson(NovelParsers.parseDetail(body))
            "bookmark_works" -> PixivCodec.illustsJson(PixivParsers.parseBookmarkWorks(body))
            "bookmark_detail" -> parseBookmarkDetail(body)
            "follow_detail" -> JsonPrimitive(PixivParsers.parseIsFollowed(body)?.toString() ?: "null").toString()
            "token" -> parseToken(body, args)
            "premium_user" -> {
                val user = PixivParsers.parseProfileUserNode(body)
                if (user == null) "null" else JsonObject(
                    PixivParsers.parseAccountInfo(user, args.longArg("now", 0L), args.stringOrEmpty("method")).mapValues { JsonPrimitive(it.value) },
                ).toString()
            }
            "error_check" -> parseErrorCheck(body)
            else -> "null"
        }
    }

    private fun parseSearch(body: String): String {
        // Web search responses carry body.illustManga; app-api responses carry illusts/next_url.
        val root = PexiovJson.parseObject(body)
        if (root?.objOrNull("body")?.objOrNull("illustManga") != null) {
            val items = PixivParsers.parseWebSearch(body)
            val total = PixivParsers.parseWebSearchTotal(body)
            return buildJsonObject {
                putJsonArray("items") { items.forEach { add(PixivCodec.illustToJson(it)) } }
                put("nextUrl", kotlinx.serialization.json.JsonNull)
                put("total", total)
            }.toString()
        }
        val batch = PixivParsers.parseAppSearchBatch(body)
        val nextElement: kotlinx.serialization.json.JsonElement =
            if (batch.nextUrl == null) kotlinx.serialization.json.JsonNull else JsonPrimitive(batch.nextUrl)
        return buildJsonObject {
            putJsonArray("items") { batch.items.forEach { add(PixivCodec.illustToJson(it)) } }
            put("nextUrl", nextElement)
            put("total", 0)
        }.toString()
    }

    private fun parseToken(body: String, args: JsonObject): String {
        val result = PixivAuth.parseTokenResponse(
            body = body,
            nowMillis = args.longArg("now", 0L),
            method = args.stringOrEmpty("method").ifBlank { "web" },
            previousAccount = emptyMap(),
        ) ?: return "null"
        return buildJsonObject {
            put("accessToken", result.accessToken)
            put("refreshToken", result.refreshToken)
            put("expiresIn", result.expiresIn)
            put("expiresAt", result.account["expiresAt"].orEmpty().toLongOrNull() ?: 0L)
            put("userId", result.userId)
            put("userName", result.userName)
            put("userAvatar", result.userAvatar)
            put("account", JsonObject(result.account.mapValues { JsonPrimitive(it.value) }))
        }.toString()
    }

    /**
     * `v2/illust/bookmark/detail`：返回 { isBookmarked, restrict, tags, suggestions }。
     * 对应上游 BookmarkApi.parseDetail：已收藏时 tags 为已注册标签，未收藏时给出建议标签。
     */
    private fun parseBookmarkDetail(body: String): String {
        val root = PexiovJson.parseObject(body) ?: return "null"
        val detail = root.objOrNull("bookmark_detail") ?: return "null"
        val isBookmarked = detail.stringOrEmpty("is_bookmarked") == "true"
        val tags = detail.arrayOrNull("tags")?.mapNotNull { element ->
            val item = element as? JsonObject ?: return@mapNotNull null
            val name = item.stringOrEmpty("name")
            if (name.isBlank()) return@mapNotNull null
            buildJsonObject {
                put("name", name)
                put("registered", item.stringOrEmpty("is_registered") == "true")
            }
        } ?: emptyList()
        return buildJsonObject {
            put("isBookmarked", isBookmarked)
            put("restrict", detail.stringOrEmpty("restrict"))
            putJsonArray("tags") { tags.forEach { add(it) } }
        }.toString()
    }

    private fun parseErrorCheck(body: String): String {
        val root = PexiovJson.parseObject(body) ?: return "{\"error\":false}"
        val error = root["error"] ?: return "{\"error\":false}"
        val isError = !(error is JsonPrimitive && (error.content == "false" || error is kotlinx.serialization.json.JsonNull))
        return buildJsonObject {
            put("error", isError)
            put("message", root.stringOrEmpty("message").ifBlank { root.stringOrEmpty("error") })
        }.toString()
    }

    /** `profile/all` 的 `body.illusts` / `body.manga` / `body.novel` 键集合。 */
    private fun parseUserWorkIds(body: String): List<String> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        val b = root.objOrNull("body") ?: return emptyList()
        val ids = linkedSetOf<String>()
        listOf("illusts", "manga", "illustManga").forEach { key ->
            val obj = b.objOrNull(key) ?: return@forEach
            obj.keys.forEach { ids.add(it) }
        }
        return ids.take(12)
    }

    // ---- pure logic ops exposed to ArkTS ----

    fun parseSearchInput(raw: String): String {
        val parsed = SearchQuery.parse(raw)
        return buildJsonObject {
            putJsonArray("keywords") { parsed.keywords.forEach { add(JsonPrimitive(it)) } }
            putJsonArray("tags") { parsed.tags.forEach { add(JsonPrimitive(it)) } }
            put("isTagOnly", parsed.isTagOnly)
            put("keywordWord", parsed.keywordWord)
            put("tagWord", parsed.tagWord)
        }.toString()
    }

    /** 对作品列表应用 R-18 / R-18G / AI / 屏蔽规则，入参与返回均为 PixivCodec 的 Illust JSON。 */
    fun filterIllusts(illustsJson: String, settingsJson: String = "{}", muteJson: String = "[]"): String {
        val settingsObj = PexiovJson.parseObject(settingsJson) ?: JsonObject(emptyMap())
        val settings = ContentFilter.applyInterlock(
            r18 = settingsObj.booleanArg("r18", false),
            r18g = settingsObj.booleanArg("r18g", false),
            ai = settingsObj.booleanArg("showAi", true),
        )
        val mute = MuteCodec.decode(muteJson)
        val array = PexiovJson.parseElement(illustsJson) as? JsonArray ?: return "[]"
        val items = array.mapNotNull { element -> decodeIllust(element as? JsonObject) }
        return PixivCodec.illustsJson(ContentFilter.visible(items, settings, mute))
    }

    fun filterIllustsWithRules(illustsJson: String, settingsJson: String, muteJson: String, minBookmarks: Int, minViews: Int, requiredTags: List<String>): String {
        val filtered = filterIllusts(illustsJson, settingsJson, muteJson)
        val array = PexiovJson.parseElement(filtered) as? JsonArray ?: return "[]"
        val items = array.mapNotNull { decodeIllust(it as? JsonObject) }
            .filter { SearchRules.matches(it, minBookmarks, minViews, requiredTags) }
        return PixivCodec.illustsJson(items)
    }

    private fun decodeIllust(obj: JsonObject?): Illust? {
        if (obj == null) return null
        return Illust(
            rank = obj.intArg("rank", 0),
            id = obj.longArg("id", 0L),
            title = obj.stringOrEmpty("title"),
            userName = obj.stringOrEmpty("userName"),
            userId = obj.longArg("userId", 0L),
            tags = obj.arrayOrNull("tags")?.mapNotNull { (it as? JsonPrimitive)?.content } ?: emptyList(),
            width = obj.intArg("width", 0),
            height = obj.intArg("height", 0),
            viewCount = obj.intArg("viewCount", 0),
            thumbUrl = obj.stringOrEmpty("thumbUrl"),
            bookmarkCount = obj.intArg("bookmarkCount", 0),
            type = obj.intArg("type", 0),
            pageCount = obj.intArg("pageCount", 1),
            likeCount = obj.intArg("likeCount", 0),
            createDate = obj.stringOrEmpty("createDate"),
            xRestrict = obj.intArg("xRestrict", 0),
            aiType = obj.intArg("aiType", 0),
            comment = obj.stringOrEmpty("comment"),
            seriesId = obj.longArg("seriesId", 0L),
            seriesTitle = obj.stringOrEmpty("seriesTitle"),
            seriesOrder = obj.intArg("seriesOrder", 0),
        )
    }

    private fun JsonObject.intArg(key: String, fallback: Int): Int =
        (this[key] as? JsonPrimitive)?.content?.toIntOrNull() ?: fallback

    private fun JsonObject.longArg(key: String, fallback: Long): Long =
        (this[key] as? JsonPrimitive)?.content?.toLongOrNull() ?: fallback

    private fun JsonObject.booleanArg(key: String, fallback: Boolean): Boolean =
        (this[key] as? JsonPrimitive)?.content?.toBooleanStrictOrNull() ?: fallback

    @Suppress("unused")
    private fun unusedMute(mute: MuteRules): MuteRules = mute
}
