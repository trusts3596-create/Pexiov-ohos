package com.nexio.pexiov.pixiv

import com.nexio.pexiov.models.RankingMode

/**
 * pixiv 请求地址的纯构建函数（移植自上游 `PixivUrls`，无平台依赖）。
 * 只负责拼 URL；鉴权头、Cookie、解析由网络层 / 解析器处理。
 */
object PixivUrls {

    const val WEB_BASE: String = "https://www.pixiv.net"
    const val APP_API_BASE: String = "https://app-api.pixiv.net"
    const val OAUTH_TOKEN_URL: String = "https://oauth.secure.pixiv.net/auth/token"
    const val IMAGE_REFERER: String = "https://www.pixiv.net/"
    const val USER_AGENT_WEB: String = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    const val USER_AGENT_APP: String = "PixivAndroidApp/5.0.234 (Android 14; Pixel 8)"

    /** 等价于 Java `URLEncoder.encode(value, "UTF-8")`（表单编码：空格 -> '+'）。 */
    fun encode(value: String): String {
        val out = StringBuilder()
        for (byte in value.encodeToByteArray()) {
            val ch = byte.toInt() and 0xFF
            val c = ch.toChar()
            if (c.isLetterOrDigit() && ch < 0x80 || c == '.' || c == '-' || c == '*' || c == '_') {
                out.append(c)
            } else if (c == ' ') {
                out.append('+')
            } else {
                out.append('%')
                out.append("0123456789ABCDEF"[ch shr 4])
                out.append("0123456789ABCDEF"[ch and 0xF])
            }
        }
        return out.toString()
    }

    /** 网页排行：date 为 YYYYMMDD，可翻历史。 */
    fun ranking(mode: RankingMode, page: Int, date: String?): String {
        val datePart = if (!date.isNullOrBlank()) "&date=$date" else ""
        return "$WEB_BASE/ranking.php?mode=${mode.apiValue}&content=illust&p=$page$datePart&format=json"
    }

    /** R18 排行对应的 app-api 合法档位。 */
    fun r18ApiMode(mode: RankingMode): String = when (mode) {
        RankingMode.WEEKLY_R18 -> "week_r18"
        RankingMode.MALE_R18 -> "day_male_r18"
        RankingMode.FEMALE_R18 -> "day_female_r18"
        else -> "day_r18"
    }

    /** R18 排行（app-api）：date 为 YYYYMMDD 时转成 YYYY-MM-DD。 */
    fun r18Ranking(mode: RankingMode, page: Int, date: String?): String {
        val offset = (page - 1) * 30
        val datePart = if (!date.isNullOrBlank() && date.length == 8) {
            "&date=${date.substring(0, 4)}-${date.substring(4, 6)}-${date.substring(6, 8)}"
        } else {
            ""
        }
        return "$APP_API_BASE/v1/illust/ranking?mode=${r18ApiMode(mode)}" +
            "&filter=for_android&offset=$offset$datePart"
    }

    /** 推荐首屏固定入口；只接受 app-api 推荐端点的 next_url，避免误请求外部地址。 */
    fun recommended(nextUrl: String? = null): String =
        nextUrl?.takeIf { it.startsWith("$APP_API_BASE/v1/illust/recommended") }
            ?: "$APP_API_BASE/v1/illust/recommended?filter=for_android&include_ranking_illusts=false"

    fun following(owner: Long, visibility: String, offset: Int): String {
        require(owner > 0 && offset >= 0)
        return "$APP_API_BASE/v1/user/following?user_id=$owner&restrict=$visibility&filter=for_android&offset=$offset"
    }

    fun bookmarks(userId: Long): String =
        "$APP_API_BASE/v1/user/bookmarks/illust?user_id=$userId&restrict=public&filter=for_android"

    fun related(illustId: Long): String =
        "$APP_API_BASE/v2/illust/related?illust_id=$illustId&filter=for_android"

    fun trendingTags(): String = "$APP_API_BASE/v1/trending-tags/illust?filter=for_android"

    private fun appSearchWord(query: String): Pair<String, String> {
        val parsed = SearchQuery.parse(query)
        return if (parsed.isTagOnly) {
            parsed.tagWord to "exact_match_for_tags"
        } else {
            (parsed.keywordWord.ifBlank { parsed.word }.ifBlank { query.trim() }) to "keyword"
        }
    }

    private fun webSearchWord(query: String): Pair<String, String> {
        val parsed = SearchQuery.parse(query)
        return if (parsed.isTagOnly) {
            parsed.tagWord to "s_tag_full"
        } else {
            (parsed.keywordWord.ifBlank { parsed.word }.ifBlank { query.trim() }) to "s_tc"
        }
    }

    fun popularPreview(query: String): String {
        val (word, target) = appSearchWord(query)
        return "$APP_API_BASE/v1/search/popular-preview/illust?word=${encode(word)}" +
            "&search_target=$target&filter=for_android"
    }

    fun searchUsers(query: String): String =
        "$APP_API_BASE/v1/search/user?word=${encode(query)}&filter=for_android"

    fun illustDetail(illustId: Long): String = "$WEB_BASE/ajax/illust/$illustId"

    fun tagInfo(tag: String): String = "$WEB_BASE/ajax/search/tags/${encode(tag)}"

    fun userWorkIds(userId: Long): String = "$WEB_BASE/ajax/user/$userId/profile/all"

    fun userWorks(userId: Long, ids: String): String =
        "$WEB_BASE/ajax/user/$userId/profile/illusts?$ids&work_category=illustManga&is_first_page=1"

    fun userInfo(userId: Long): String = "$WEB_BASE/ajax/user/$userId?full=1&lang=zh"

    /**
     * 登录态搜索接口。[sort]：0 = 热门、1 = 日期递减、2 = 日期递增。
     * 非会员热度后续页返回 null 表示「非会员热度已到底」。
     */
    fun appSearch(
        query: String,
        page: Int,
        sort: Int,
        isPremium: Boolean,
        startDate: String? = null,
        endDate: String? = null,
    ): String? {
        if (sort == 0 && !isPremium && page == 1) return popularPreview(query)
        if (sort == 0 && !isPremium) return null
        val order = when (sort) {
            0 -> "popular_desc"
            1 -> "date_desc"
            else -> "date_asc"
        }
        val offset = (page - 1) * 30
        val (word, target) = appSearchWord(query)
        return "$APP_API_BASE/v1/search/illust?word=${encode(word)}&sort=$order" +
            "&search_target=$target&filter=for_android&offset=$offset" +
            dateRange("start_date", "end_date", startDate, endDate)
    }

    private fun dateRange(startKey: String, endKey: String, start: String?, end: String?): String {
        val builder = StringBuilder()
        if (!start.isNullOrEmpty()) builder.append("&").append(startKey).append("=").append(start)
        if (!end.isNullOrEmpty()) builder.append("&").append(endKey).append("=").append(end)
        return builder.toString()
    }

    fun webSearch(
        query: String,
        page: Int,
        sort: Int = 1,
        startDate: String? = null,
        endDate: String? = null,
    ): String {
        val (word, mode) = webSearchWord(query)
        val q = encode(word)
        val order = when (sort) {
            0 -> "popular_d"
            1 -> "date_d"
            else -> "date"
        }
        return "$WEB_BASE/ajax/search/artworks/$q?word=$q&order=$order&mode=all" +
            "&p=$page&s_mode=$mode&type=all&lang=zh" +
            dateRange("scd", "ecd", startDate, endDate)
    }

    fun novelSearch(query: String, page: Int = 1): String {
        val (word, mode) = webSearchWord(query)
        val q = encode(word)
        return "$WEB_BASE/ajax/search/novels/$q?word=$q&order=date_d&mode=all&p=$page&s_mode=$mode"
    }

    fun novelDetail(id: Long): String = "$WEB_BASE/ajax/novel/$id"

    /** 站内小说 / 作品网页地址（用于分享）。 */
    fun illustPage(id: Long): String = "$WEB_BASE/artworks/$id"

    fun userPage(id: Long): String = "$WEB_BASE/users/$id"
}
