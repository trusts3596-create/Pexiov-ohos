package com.nexio.pexiov.repository

import com.nexio.pexiov.pixiv.PixivAuth
import com.nexio.pexiov.pixiv.PixivUrls
import com.nexio.pexiov.pixiv.SearchQuery
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

/**
 * A platform-neutral HTTP request description.
 *
 * Upstream `PixivRepository` executes these requests with OkHttp. On HarmonyOS the execution is
 * done by ArkTS (`@ohos.net.http`) which has native TLS/ECH/proxy integration, while URL building,
 * auth header rules and response parsing stay in the shared KMP layer (this module).
 */
data class HttpRequestSpec(
    val method: String,
    val url: String,
    val headers: Map<String, String>,
    val formBody: String? = null,
) {
    fun toJson(): String = buildJsonObject {
        put("method", method)
        put("url", url)
        putJsonObject("headers") { headers.forEach { (k, v) -> put(k, v) } }
        put("formBody", formBody ?: "")
    }.toString()
}

/**
 * Request builders ported from upstream `PixivRepository` / `AuthManager` / `BookmarkApi`.
 * `accessToken` is passed in by the caller (the token store lives on the ArkTS side).
 */
object PixivRequests {

    private const val ACCEPT_JA = "ja,en;q=0.8"
    private const val ACCEPT_ZH = "zh-CN"

    private fun baseHeaders(ua: String, referer: String? = null, language: String? = null, token: String? = null): LinkedHashMap<String, String> {
        val headers = linkedMapOf("User-Agent" to ua)
        if (referer != null) headers["Referer"] = referer
        if (language != null) headers["Accept-Language"] = language
        if (!token.isNullOrBlank()) headers["Authorization"] = "Bearer $token"
        return headers
    }

    /** 网页排行（未登录可用）。 */
    fun ranking(mode: String, page: Int, date: String?): HttpRequestSpec {
        val m = com.nexio.pexiov.models.RankingMode.fromApiValue(mode)
            ?: com.nexio.pexiov.models.RankingMode.DAILY
        return HttpRequestSpec(
            method = "GET",
            url = PixivUrls.ranking(m, page, date),
            headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_JA),
        )
    }

    /** R18 排行：app-api，需登录。 */
    fun rankingR18(mode: String, page: Int, date: String?, accessToken: String): HttpRequestSpec {
        val m = com.nexio.pexiov.models.RankingMode.fromApiValue(mode)
            ?: com.nexio.pexiov.models.RankingMode.DAILY_R18
        return HttpRequestSpec(
            method = "GET",
            url = PixivUrls.r18Ranking(m, page, date),
            headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
        )
    }

    fun recommended(nextUrl: String?, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.recommended(nextUrl),
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    fun related(illustId: Long, accessToken: String?): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.related(illustId),
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    fun trendingTags(accessToken: String?): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.trendingTags(),
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    /** 画师搜索走 app-api，需要登录令牌（未登录时调用方直接返回空列表）。 */
    fun searchUsers(query: String, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.searchUsers(query),
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    /**
     * 搜索请求构造：
     * - 未登录：网页搜索接口；
     * - 已登录：app-api（会员热度分页 / 非会员热度首页 popular-preview）。
     * 返回 null 表示非会员热度翻页已到底（与上游 `appSearch` 语义一致）。
     */
    fun search(
        query: String,
        page: Int,
        sort: Int,
        startDate: String?,
        endDate: String?,
        accessToken: String?,
        isPremium: Boolean,
        nextUrl: String? = null,
    ): HttpRequestSpec? {
        if (accessToken.isNullOrBlank()) {
            return HttpRequestSpec(
                method = "GET",
                url = PixivUrls.webSearch(query, page, sort, startDate, endDate),
                headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_JA),
            )
        }
        if (!nextUrl.isNullOrBlank() && nextUrl.startsWith(PixivUrls.APP_API_BASE + "/v1/search/")) {
            return HttpRequestSpec(
                method = "GET",
                url = nextUrl,
                headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
            )
        }
        val url = PixivUrls.appSearch(query, page, sort, isPremium, startDate, endDate) ?: return null
        val headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken)
            .also { it["Referer"] = PixivUrls.IMAGE_REFERER }
        return HttpRequestSpec(method = "GET", url = url, headers = headers)
    }

    fun novelSearch(query: String, page: Int): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.novelSearch(query, page),
        headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_JA),
    )

    fun illustDetail(illustId: Long): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.illustDetail(illustId),
        headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_ZH),
    )

    fun novelDetail(id: Long): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.novelDetail(id),
        headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_ZH),
    )

    fun userInfo(userId: Long): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.userInfo(userId),
        headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_ZH),
    )

    fun userWorkIds(userId: Long): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.userWorkIds(userId),
        headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_ZH),
    )

    fun userWorks(userId: Long, idsQuery: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.userWorks(userId, idsQuery),
        headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_ZH),
    )

    fun tagInfo(tag: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.tagInfo(tag),
        headers = baseHeaders(PixivUrls.USER_AGENT_WEB, referer = PixivUrls.IMAGE_REFERER, language = ACCEPT_ZH),
    )

    fun following(owner: Long, visibility: String, offset: Int, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.following(owner, visibility, offset),
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    fun bookmarks(userId: Long, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = PixivUrls.bookmarks(userId),
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    fun followDetail(userId: Long, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = "https://app-api.pixiv.net/v1/user/follow/detail?user_id=$userId",
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    fun followChange(userId: Long, follow: Boolean, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "POST",
        url = if (follow) "https://app-api.pixiv.net/v1/user/follow/add" else "https://app-api.pixiv.net/v1/user/follow/delete",
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
        formBody = PixivAuth.encodeForm(linkedMapOf("user_id" to userId.toString(), "restrict" to "public")),
    )

    fun userDetail(userId: Long, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = "https://app-api.pixiv.net/v1/user/detail?user_id=$userId&filter=for_android",
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    fun bookmarkDetail(illustId: Long, accessToken: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = "https://app-api.pixiv.net/v2/illust/bookmark/detail?illust_id=$illustId",
        headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
    )

    /** 收藏 / 取消收藏。`target == null` 表示删除；否则按 visibility + tags 添加。 */
    fun bookmarkChange(illustId: Long, accessToken: String, visibility: String?, tags: List<String>): HttpRequestSpec {
        val remove = visibility == null
        val form = linkedMapOf("illust_id" to illustId.toString())
        if (!remove) {
            form["restrict"] = visibility
            if (tags.isNotEmpty()) form["tags[]"] = tags.joinToString(" ")
        }
        return HttpRequestSpec(
            method = "POST",
            url = if (remove) "https://app-api.pixiv.net/v1/illust/bookmark/delete" else "https://app-api.pixiv.net/v2/illust/bookmark/add",
            headers = baseHeaders(PixivUrls.USER_AGENT_APP, language = ACCEPT_ZH, token = accessToken),
            formBody = PixivAuth.encodeForm(form),
        )
    }

    /** OAuth：authorization_code 换令牌。clientTime / clientHash 由 ArkTS 侧 MD5 计算后传入。 */
    fun tokenExchange(code: String, codeVerifier: String, clientTime: String, clientHash: String): HttpRequestSpec = HttpRequestSpec(
        method = "POST",
        url = PixivUrls.OAUTH_TOKEN_URL,
        headers = PixivAuth.tokenRequestHeaders(clientTime, clientHash),
        formBody = PixivAuth.encodeForm(PixivAuth.exchangeCodeForm(code, codeVerifier)),
    )

    /** OAuth：refresh_token 续期。 */
    fun tokenRefresh(refreshToken: String, clientTime: String, clientHash: String): HttpRequestSpec = HttpRequestSpec(
        method = "POST",
        url = PixivUrls.OAUTH_TOKEN_URL,
        headers = PixivAuth.tokenRequestHeaders(clientTime, clientHash),
        formBody = PixivAuth.encodeForm(PixivAuth.refreshTokenForm(refreshToken)),
    )

    /** 图片请求（i.pximg.net 必须带 Referer）。 */
    fun image(url: String): HttpRequestSpec = HttpRequestSpec(
        method = "GET",
        url = url,
        headers = linkedMapOf("User-Agent" to PixivUrls.USER_AGENT_WEB, "Referer" to PixivUrls.IMAGE_REFERER),
    )

    /** 把标签解析成搜索词（`#标签`）。 */
    fun tagSearchToken(tag: String): String = SearchQuery.tagToken(tag)
}

@Suppress("unused")
private fun jsonArrayOf(list: List<String>): JsonArray = buildJsonArray { list.forEach { add(JsonPrimitive(it)) } }

@Suppress("unused")
private fun emptyObject(): JsonObject = JsonObject(emptyMap())
