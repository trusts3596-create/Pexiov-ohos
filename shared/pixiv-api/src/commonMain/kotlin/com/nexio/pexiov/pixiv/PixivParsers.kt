package com.nexio.pexiov.pixiv

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.arrayOrNull
import com.nexio.pexiov.core.boolOr
import com.nexio.pexiov.core.flexIntOr
import com.nexio.pexiov.core.intOrZero
import com.nexio.pexiov.core.longOrZero
import com.nexio.pexiov.core.objOrNull
import com.nexio.pexiov.core.stringOrEmpty
import com.nexio.pexiov.models.Illust
import com.nexio.pexiov.models.PixivUser
import com.nexio.pexiov.models.RecommendBatch
import com.nexio.pexiov.models.TagInfo
import com.nexio.pexiov.models.UserProfile
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * pixiv 各接口 JSON 响应的纯解析函数（移植自上游 `PixivParsers`，Gson -> kotlinx.serialization）。
 * 数组缺失 / 结构不符时返回空列表或 null，不抛异常（字段缺省按 0 / 空串处理）。
 */
object PixivParsers {

    /** 网页排行 `ranking.php?format=json` 的 `contents`。 */
    fun parseRankingWeb(body: String): List<Illust> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        val contents = root.arrayOrNull("contents") ?: return emptyList()
        return contents.mapNotNull { element ->
            val obj = element as? JsonObject ?: return@mapNotNull null
            Illust(
                rank = obj.intOrZero("rank"),
                id = obj.longOrZero("illust_id"),
                title = obj.stringOrEmpty("title"),
                userName = obj.stringOrEmpty("user_name"),
                userId = obj.longOrZero("user_id"),
                tags = obj.arrayOrNull("tags")?.mapNotNull { (it as? JsonPrimitive)?.content } ?: emptyList(),
                width = obj.intOrZero("width"),
                height = obj.intOrZero("height"),
                viewCount = obj.intOrZero("view_count"),
                thumbUrl = obj.stringOrEmpty("url"),
                // 2026 ranking.php JSON dropped `bookmark_count` and only carries `rating_count`.
                bookmarkCount = obj.intOrZero("bookmark_count").takeIf { it > 0 } ?: obj.intOrZero("rating_count"),
                type = obj.intOrZero("illust_type"),
                pageCount = obj.flexIntOr("illust_page_count", 1).coerceAtLeast(1),
            )
        }
    }

    /** app-api 通用 `illusts` 数组（排行 / 推荐 / 相关 / 收藏 / 搜索）。 */
    fun parseAppRanking(body: String): List<Illust> = parseAppIllusts(body)

    fun parseRecommendBatch(body: String): RecommendBatch {
        val root = PexiovJson.parseObject(body) ?: return RecommendBatch(emptyList(), null)
        return RecommendBatch(items = parseAppIllusts(body), nextUrl = nextUrlOf(root))
    }

    fun parseAppSearchBatch(body: String): RecommendBatch = parseRecommendBatch(body)

    private fun nextUrlOf(root: JsonObject): String? =
        root["next_url"]?.let { (it as? JsonPrimitive)?.takeIf { p -> p.isString }?.content }
            ?.takeIf { it.isNotBlank() }

    private fun parseAppIllusts(body: String): List<Illust> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        val illusts = root.arrayOrNull("illusts") ?: return emptyList()
        return illusts.mapIndexedNotNull { index, element ->
            val obj = element as? JsonObject ?: return@mapIndexedNotNull null
            parseAppIllust(obj, index + 1)
        }
    }

    fun parseAppIllust(obj: JsonObject, rank: Int): Illust {
        val images = obj.objOrNull("image_urls")
        val series = obj.objOrNull("series")
        val user = obj.objOrNull("user")
        return Illust(
            rank = rank,
            id = obj.longOrZero("id"),
            title = obj.stringOrEmpty("title"),
            userName = user?.stringOrEmpty("name").orEmpty(),
            userId = user?.longOrZero("id") ?: 0L,
            tags = obj.tagNames(),
            width = obj.intOrZero("width"),
            height = obj.intOrZero("height"),
            viewCount = obj.intOrZero("total_view"),
            thumbUrl = images?.stringOrEmpty("medium").orEmpty().ifBlank { images?.stringOrEmpty("square_medium").orEmpty() },
            bookmarkCount = obj.intOrZero("total_bookmarks"),
            type = when (obj.stringOrEmpty("type")) {
                "manga" -> 1
                "ugoira" -> 2
                else -> obj.intOrZero("illustType")
            },
            pageCount = obj.flexIntOr("page_count", obj.flexIntOr("pageCount", 1)).coerceAtLeast(1),
            seriesId = series?.longOrZero("id") ?: 0L,
            seriesTitle = series?.stringOrEmpty("title").orEmpty(),
            seriesOrder = series?.intOrZero("order") ?: 0,
            createDate = obj.stringOrEmpty("create_date"),
            xRestrict = obj.intOrZero("x_restrict"),
            aiType = obj.flexIntOr("illust_ai_type", obj.intOrZero("ai_type")),
        )
    }

    /** 网页搜索响应里的作品总数 `body.illustManga.total`。 */
    fun parseWebSearchTotal(body: String): Int {
        val root = PexiovJson.parseObject(body) ?: return 0
        return root.objOrNull("body")?.objOrNull("illustManga")?.intOrZero("total") ?: 0
    }

    /** 网页搜索 `ajax/search/artworks/{q}` 的 `body.illustManga.data`。 */
    fun parseWebSearch(body: String): List<Illust> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        val data = root.objOrNull("body")?.objOrNull("illustManga")?.arrayOrNull("data") ?: return emptyList()
        return data.mapIndexedNotNull { index, element ->
            val obj = element as? JsonObject ?: return@mapIndexedNotNull null
            Illust(
                rank = index + 1,
                id = obj.stringOrEmpty("id").toLongOrNull() ?: 0L,
                title = obj.stringOrEmpty("title"),
                userName = obj.stringOrEmpty("userName"),
                userId = obj.stringOrEmpty("userId").toLongOrNull() ?: 0L,
                tags = obj.arrayOrNull("tags")?.mapNotNull { (it as? JsonPrimitive)?.takeIf { p -> p.isString }?.content }
                    ?: emptyList(),
                width = obj.intOrZero("width"),
                height = obj.intOrZero("height"),
                viewCount = 0,
                thumbUrl = obj.stringOrEmpty("url"),
                bookmarkCount = obj.intOrZero("bookmarkCount"),
                type = obj.intOrZero("illustType"),
                pageCount = obj.flexIntOr("pageCount", 1).coerceAtLeast(1),
                xRestrict = obj.intOrZero("xRestrict"),
                aiType = obj.intOrZero("aiType"),
            )
        }
    }

    private fun parseTagTranslations(nodes: JsonArray?): Map<String, String> {
        if (nodes == null) return emptyMap()
        val out = LinkedHashMap<String, String>()
        nodes.forEach { element ->
            val obj = element as? JsonObject ?: return@forEach
            val tag = obj.stringOrEmpty("tag")
            if (tag.isEmpty()) return@forEach
            val tr = obj.objOrNull("translation") ?: return@forEach
            val value = listOf("zh", "zh_tw", "zh-CN", "en")
                .mapNotNull { key ->
                    (tr[key] as? JsonPrimitive)?.takeIf { it.isString }?.content?.takeIf { it.isNotBlank() }
                }
                .firstOrNull()
                ?: tr.entries.firstOrNull { (it.value as? JsonPrimitive)?.isString == true && (it.value as JsonPrimitive).content.isNotBlank() }
                    ?.value?.let { (it as JsonPrimitive).content }
            if (!value.isNullOrBlank() && value != tag) out[tag] = value
        }
        return out
    }

    /** 网页作品详情 `ajax/illust/{id}`：`tags` 是对象 `{ tags: [{ tag }] }`，不是数组。 */
    fun parseWebIllust(body: String): Illust? {
        val root = PexiovJson.parseObject(body) ?: return null
        val b = root.objOrNull("body") ?: return null
        val id = b.stringOrEmpty("id").toLongOrNull() ?: return null
        if (id == 0L) return null
        val series = b.objOrNull("seriesNavData")
        return Illust(
            rank = 1,
            id = id,
            title = b.stringOrEmpty("title"),
            userName = b.stringOrEmpty("userName"),
            userId = b.stringOrEmpty("userId").toLongOrNull() ?: 0L,
            tags = b.objOrNull("tags")?.arrayOrNull("tags")?.mapNotNull {
                (it as? JsonObject)?.stringOrEmpty("tag")?.takeIf { tag -> tag.isNotEmpty() }
            } ?: emptyList(),
            tagTranslations = parseTagTranslations(b.objOrNull("tags")?.arrayOrNull("tags")),
            width = b.intOrZero("width"),
            height = b.intOrZero("height"),
            viewCount = b.intOrZero("viewCount"),
            thumbUrl = b.objOrNull("urls")?.stringOrEmpty("thumb").orEmpty(),
            bookmarkCount = b.intOrZero("bookmarkCount"),
            type = b.intOrZero("illustType"),
            pageCount = b.flexIntOr("pageCount", 1).coerceAtLeast(1),
            likeCount = b.intOrZero("likeCount"),
            createDate = b.stringOrEmpty("createDate"),
            xRestrict = b.intOrZero("xRestrict"),
            aiType = b.intOrZero("aiType"),
            comment = b.stringOrEmpty("illustComment"),
            seriesId = series?.stringOrEmpty("seriesId")?.toLongOrNull() ?: series?.longOrZero("id") ?: 0L,
            seriesTitle = series?.stringOrEmpty("title").orEmpty(),
            seriesOrder = series?.intOrZero("order") ?: 0,
            seriesPrevId = series?.objOrNull("prev")?.stringOrEmpty("id")?.toLongOrNull() ?: 0L,
            seriesNextId = series?.objOrNull("next")?.stringOrEmpty("id")?.toLongOrNull() ?: 0L,
        )
    }

    /** 标签信息 `ajax/search/tags/{tag}`：pixpedia 词条 + 译文 + 上下级标签 + 详细说明。 */
    fun parseTagInfo(body: String, fallbackTag: String, language: String = "zh", country: String = ""): TagInfo? {
        val root = PexiovJson.parseObject(body) ?: return null
        val b = root.objOrNull("body") ?: return null
        val tag = b.stringOrEmpty("tag").ifBlank { fallbackTag }
        val pixpedia = b.objOrNull("pixpedia")
        val abstract = pixpedia?.stringOrEmpty("abstract").orEmpty()
        val siblings = pixpedia?.arrayOrNull("siblingsTags")?.mapNotNull { (it as? JsonPrimitive)?.content?.takeIf { v -> v.isNotBlank() } }.orEmpty()
        val children = pixpedia?.arrayOrNull("childrenTags")?.mapNotNull { (it as? JsonPrimitive)?.content?.takeIf { v -> v.isNotBlank() } }.orEmpty()
        val description = parsePixpediaDescription(pixpedia?.objOrNull("description"), language, country)
        val names = b.objOrNull("tagTranslation")?.objOrNull(tag)
        val order = when {
            language == "ja" -> listOf("ja", "zh_tw", "zh", "en")
            language == "zh" && country in setOf("TW", "HK", "MO") -> listOf("zh_tw", "zh", "en")
            language == "zh" -> listOf("zh", "zh_tw", "en")
            else -> listOf("en", "zh", "zh_tw")
        }
        val picked = order.firstNotNullOfOrNull { key ->
            names?.stringOrEmpty(key)?.trim()?.takeIf { it.isNotEmpty() }?.let { key to it }
        }
        val romaji = names?.stringOrEmpty("romaji").orEmpty()
        val yomigana = pixpedia?.stringOrEmpty("yomigana").orEmpty()
        val parentTag = pixpedia?.stringOrEmpty("parentTag").orEmpty().ifBlank {
            val trail = b.objOrNull("breadcrumbs")?.arrayOrNull("successor")?.mapNotNull {
                (it as? JsonObject)?.stringOrEmpty("tag")?.takeIf { v -> v.isNotEmpty() }
            }.orEmpty()
            val at = trail.indexOf(tag)
            if (at > 0) trail[at - 1] else ""
        }
        val rich = description.isNotBlank() || siblings.isNotEmpty() || children.isNotEmpty()
        return TagInfo(
            tag = tag,
            abstract = abstract,
            coverUrl = pixpedia?.stringOrEmpty("image").orEmpty(),
            hasPixpedia = pixpedia != null && (abstract.isNotBlank() || rich),
            translation = picked?.second.orEmpty(),
            yomigana = yomigana,
            romaji = romaji,
            description = description,
            siblings = siblings,
            children = children,
            parentTag = parentTag.takeIf { it != tag }.orEmpty(),
            translationLang = picked?.first.orEmpty(),
        )
    }

    private fun parsePixpediaDescription(description: JsonObject?, language: String, country: String): String {
        if (description == null) return ""
        val wanted = when {
            language == "ja" -> listOf("ja")
            language == "zh" && country in setOf("TW", "HK", "MO") -> listOf("zh_tw", "zh", "ja", "en")
            language == "zh" -> listOf("zh", "zh_tw", "ja", "en")
            else -> listOf("en", "ja")
        }
        val parts = wanted.firstNotNullOfOrNull { description[it] as? JsonArray }
            ?: description.entries.firstOrNull { it.value is JsonArray }?.value as? JsonArray
            ?: return ""
        return parts.mapNotNull { el ->
            val obj = el as? JsonObject ?: return@mapNotNull null
            val content = obj.stringOrEmpty("content").trim()
            if (content.isEmpty()) return@mapNotNull null
            if (obj.stringOrEmpty("type") == "tag") "#$content" else content
        }.joinToString("")
            .replace(Regex("\\s*\\n\\s*"), "\n")
            .trim()
    }

    /**
     * 作者作品 `ajax/user/{id}/profile/illusts` 的 `body.works`（map：id -> work）。
     * 按 id 降序（新的在前），最多取 [limit] 条。
     */
    fun parseUserWorks(body: String, limit: Int = 12): List<Illust> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        val works = root.objOrNull("body")?.objOrNull("works") ?: return emptyList()
        return works.entries
            .mapNotNull { entry ->
                val w = entry.value as? JsonObject ?: return@mapNotNull null
                val id = w.stringOrEmpty("id").toLongOrNull() ?: entry.key.toLongOrNull() ?: return@mapNotNull null
                val url = w.stringOrEmpty("url")
                if (url.isEmpty()) return@mapNotNull null
                Illust(
                    rank = 1,
                    id = id,
                    title = w.stringOrEmpty("title"),
                    userName = w.stringOrEmpty("userName"),
                    userId = w.longOrZero("userId"),
                    tags = w.tagNames(),
                    width = 0,
                    height = 0,
                    viewCount = 0,
                    thumbUrl = url.replace("/c/250x250_80_a2/", "/c/540x540_70/"),
                    type = w.intOrZero("illustType"),
                    pageCount = w.flexIntOr("pageCount", 1).coerceAtLeast(1),
                    aiType = w.intOrZero("aiType"),
                    xRestrict = w.intOrZero("xRestrict"),
                )
            }
            .sortedByDescending { it.id }
            .take(limit)
    }

    /** 热门标签 `trending-tags/illust` 的 `trend_tags[].tag`。 */
    fun parseTrendingTags(body: String): List<String> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        return root.arrayOrNull("trend_tags")?.mapNotNull { el ->
            (el as? JsonObject)?.objOrNull("tag")?.let { (it["tag"] as? JsonPrimitive)?.content }
                ?: ((el as? JsonObject)?.get("tag") as? JsonPrimitive)?.content
        } ?: emptyList()
    }

    /** 用户搜索 `v1/search/user` 的 `user_previews[].user`。 */
    fun parseUserPreviews(body: String): List<PixivUser> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        return root.arrayOrNull("user_previews")?.mapNotNull { el ->
            val obj = el as? JsonObject ?: return@mapNotNull null
            val user = obj.objOrNull("user") ?: return@mapNotNull null
            PixivUser(
                userId = user.longOrZero("id"),
                name = user.stringOrEmpty("name"),
                avatarUrl = user.objOrNull("profile_image_urls")?.stringOrEmpty("px_170x170").orEmpty(),
            )
        } ?: emptyList()
    }

    /** 画师主页资料 `ajax/user/{id}?full=1` 的 `body`。 */
    fun parseUserProfile(body: String): UserProfile? {
        val root = PexiovJson.parseObject(body)?.objOrNull("body") ?: return null
        val id = root.stringOrEmpty("userId").toLongOrNull() ?: return null
        if (id == 0L) return null
        return UserProfile(
            userId = id,
            name = root.stringOrEmpty("name"),
            avatarUrl = root.stringOrEmpty("image"),
            comment = root.stringOrEmpty("comment").replace("\r\n", "\n").trim(),
            isFollowed = root["isFollowed"]?.let { (it as? JsonPrimitive)?.content == "true" } ?: false,
            following = root.intOrZero("following"),
            illustCount = root.intOrZero("illusts"),
        )
    }

    /** 网页用户信息 `ajax/user/{id}?full=1` 的头像：优先 `imageBig`，再退回 `image`。 */
    fun parseUserAvatar(body: String): String {
        val root = PexiovJson.parseObject(body) ?: return ""
        val b = root.objOrNull("body") ?: return ""
        return b.stringOrEmpty("imageBig").ifBlank { b.stringOrEmpty("image") }
    }

    /** 是否已关注 `v1/user/follow/detail` 的 `is_followed`。 */
    fun parseIsFollowed(body: String): Boolean? {
        val regex = Regex("\"is_followed\"\\s*:\\s*(true|false)")
        return regex.find(body)?.groupValues?.get(1)?.toBoolean()
    }

    /** 会员状态 `v1/user/detail` 的 `user` 对象（原样返回供上层读取）。 */
    fun parseProfileUserNode(body: String): JsonObject? {
        val root = PexiovJson.parseObject(body) ?: return null
        return root.objOrNull("user") ?: root.objOrNull("response")?.objOrNull("user")
    }

    /** 读取账号资料（对应上游 `AccountInfo.read`）。 */
    fun parseAccountInfo(user: JsonObject, expiresAt: Long, method: String, previous: Map<String, String> = emptyMap()): Map<String, String> {
        fun value(key: String): String? = (user[key] as? JsonPrimitive)?.takeIf { it.isString }?.content?.trim()
            ?: (user[key] as? JsonPrimitive)?.content?.trim()
        fun flag(key: String): Boolean? = when (value(key)?.lowercase()) {
            "true", "1" -> true
            "false", "0" -> false
            else -> null
        }
        val email = value("mail_address") ?: value("email") ?: previous["email"].orEmpty()
        val verified = flag("is_mail_authorized") ?: flag("is_email_verified")
        val rating = if (user["x_restrict"] != null) value("x_restrict")?.toIntOrNull()?.takeIf { it in 0..2 } else null
        val premium = flag("is_premium")
        return mapOf(
            "handle" to (value("account") ?: previous["handle"].orEmpty()).orEmpty().removePrefix("@"),
            "email" to email,
            "verified" to (verified ?: previous["verified"]).toString(),
            "rating" to (rating?.toString() ?: previous["rating"].orEmpty()),
            "premium" to (premium?.toString() ?: previous["premium"].orEmpty()),
            "expiresAt" to expiresAt.toString(),
            "method" to method,
        )
    }

    /** `v1/user/following` 的 `illusts` / `user_previews` 等用户列表。 */
    fun parseFollowingUsers(body: String): List<PixivUser> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        return root.arrayOrNull("user_previews")?.mapNotNull { el ->
            val obj = el as? JsonObject ?: return@mapNotNull null
            val user = obj.objOrNull("user") ?: return@mapNotNull null
            PixivUser(
                userId = user.longOrZero("id"),
                name = user.stringOrEmpty("name"),
                avatarUrl = user.objOrNull("profile_image_urls")?.stringOrEmpty("px_170x170").orEmpty(),
            )
        } ?: emptyList()
    }

    private fun JsonObject.tagNames(): List<String> =
        arrayOrNull("tags")?.mapNotNull { item ->
            when (item) {
                is JsonObject -> item.stringOrEmpty("name").ifBlank { item.stringOrEmpty("tag") }
                is JsonPrimitive -> if (item.isString) item.content else null
                else -> null
            }?.takeIf { it.isNotBlank() }
        }.orEmpty()

    /** 收藏 / 推荐响应中隐藏或受限条目的判断（对应上游 `BookmarkApi.parseWorks`）。 */
    fun isHiddenEntry(item: JsonObject): Boolean {
        val selfHidden = item.stringOrEmpty("visible") in listOf("false", "0") ||
            item.stringOrEmpty("is_muted") in listOf("true", "1") ||
            item.stringOrEmpty("is_access_blocking_user") in listOf("true", "1")
        val user = item.objOrNull("user")
        val userHidden = user != null && (
            user.stringOrEmpty("visible") in listOf("false", "0") ||
                user.stringOrEmpty("is_muted") in listOf("true", "1") ||
                user.stringOrEmpty("is_access_blocking_user") in listOf("true", "1")
            )
        return selfHidden || userHidden
    }

    /** 收藏列表响应解析：过滤隐藏条目与无效 id。 */
    fun parseBookmarkWorks(body: String): List<Illust> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        val illusts = root.arrayOrNull("illusts") ?: return emptyList()
        return illusts.mapIndexedNotNull { index, entry ->
            val item = entry as? JsonObject ?: return@mapIndexedNotNull null
            if (isHiddenEntry(item)) return@mapIndexedNotNull null
            val work = parseAppIllust(item, index + 1)
            if (work.id <= 0) return@mapIndexedNotNull null
            work
        }.distinctBy { it.id }
    }

    fun boolFlag(obj: JsonObject, key: String): Boolean = obj.boolOr(false, key)
}
