package com.nexio.pexiov.pixiv

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.models.Illust
import com.nexio.pexiov.models.MuteRules
import com.nexio.pexiov.models.RankingMode
import com.nexio.pexiov.models.SaveFileName
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class PixivPortTest {

    private val rankingWebJson = """
        {"contents":[
          {"rank":1,"illust_id":123456,"title":"作例 &amp; テスト","user_name":"画师A","user_id":42,
           "tags":["R-18","オリジナル"],"width":800,"height":1200,"view_count":1000,
           "url":"https://i.pximg.net/c/240x480/img-master/img/2026/01/02/03/04/05/123456_p0_square1200.jpg",
           "bookmark_count":88,"illust_type":"0","illust_page_count":"3"}
        ]}
    """.trimIndent()

    @Test
    fun parsesWebRankingLikeUpstream() {
        val list = PixivParsers.parseRankingWeb(rankingWebJson)
        assertEquals(1, list.size)
        val item = list[0]
        assertEquals(1, item.rank)
        assertEquals(123456L, item.id)
        assertEquals("画师A", item.userName)
        assertEquals(listOf("R-18", "オリジナル"), item.tags)
        assertEquals(88, item.bookmarkCount)
        assertEquals(3, item.pageCount)
        assertEquals("3P", item.pageLabel)
        // web ranking.php does not carry xRestrict (same as upstream); rating falls back to 0
        assertTrue(item.ratingLabel == null)
        // masterUrl removes the /c/240x480 crop and replaces _square1200 with _master1200
        assertEquals(
            "https://i.pximg.net/img-master/img/2026/01/02/03/04/05/123456_p0_master1200.jpg",
            item.masterUrl,
        )
        assertEquals(
            "https://i.pximg.net/c/540x540_70/img-master/img/2026/01/02/03/04/05/123456_p0_master1200.jpg",
            item.coverUrl,
        )
    }

    @Test
    fun parsesWebRankingRatingCountFallback() {
        val json = """
            {"contents":[{"illust_id":153406509,"width":1350,"height":1686,"user_id":743604,"rank":1,
             "yes_rank":1,"rating_count":1959,"view_count":77293,"title":"t","date":"2026年12月19日 17:31",
             "tags":["a"],"url":"https://i.pximg.net/c/480x960/img-master/img/2026/12/19/17/31/51/153406509_p0_master1200.jpg",
             "illust_type":"0","illust_page_count":"1","user_name":"u"}]}
        """.trimIndent()
        val list = PixivParsers.parseRankingWeb(json)
        assertEquals(1, list.size)
        assertEquals(1959, list[0].bookmarkCount)
        assertEquals(77293, list[0].viewCount)
    }

    @Test
    fun parsesAppIllustBatchWithCursor() {
        val body = """
            {"illusts":[{"id":11,"title":"t","user":{"id":7,"name":"u"},
              "image_urls":{"medium":"https://i.pximg.net/c/540x540_70/img-master/img/2026/01/02/03/04/05/11_p0_master1200.jpg"},
              "tags":[{"name":"tag1","translated_name":"标签1"},"plain"],
              "width":100,"height":200,"total_view":5,"total_bookmarks":9,"type":"manga",
              "page_count":"2","x_restrict":1,"illust_ai_type":2}],
             "next_url":"https://app-api.pixiv.net/v1/illust/recommended?offset=30"}
        """.trimIndent()
        val batch = PixivParsers.parseRecommendBatch(body)
        assertEquals(1, batch.items.size)
        assertNotNull(batch.nextUrl)
        val item = batch.items[0]
        assertEquals(11L, item.id)
        assertTrue(item.isManga)
        assertEquals(listOf("tag1", "plain"), item.tags)
        assertEquals(2, item.pageCount)
        assertEquals(1, item.xRestrict)
        assertEquals(2, item.aiType)
    }

    @Test
    fun parsesWebDetailWithNullSeriesAndTagTranslations() {
        val body = """
            {"body":{"id":"999","title":"detail","userName":"U","userId":"5",
              "tags":{"tags":[{"tag":"猫","translation":{"zh":"猫"}},{"tag":"original"}]},
              "width":10,"height":20,"viewCount":3,"urls":{"thumb":"https://i.pximg.net/x_p0_master1200.jpg"},
              "bookmarkCount":4,"illustType":1,"pageCount":2,"likeCount":6,
              "createDate":"2026-01-02T03:04:05+09:00","xRestrict":0,"aiType":1,
              "seriesNavData":null}}
        """.trimIndent()
        val detail = PixivParsers.parseWebIllust(body)
        assertNotNull(detail)
        assertEquals(999L, detail.id)
        assertEquals(listOf("猫", "original"), detail.tags)
        // translation identical to the tag itself is skipped, matching upstream parseTagTranslations
        assertTrue(detail.tagTranslations.isEmpty())
        assertEquals(2, detail.pageCount)
        assertEquals(6, detail.likeCount)
        assertEquals("2026-01-02", detail.createDateLabel)
    }

    @Test
    fun buildsUrlsLikeUpstream() {
        assertEquals(
            "https://www.pixiv.net/ranking.php?mode=daily&content=illust&p=2&date=20260102&format=json",
            PixivUrls.ranking(RankingMode.DAILY, 2, "20260102"),
        )
        assertEquals(
            "https://app-api.pixiv.net/v1/illust/ranking?mode=week_r18&filter=for_android&offset=30&date=2026-01-02",
            PixivUrls.r18Ranking(RankingMode.WEEKLY_R18, 2, "20260102"),
        )
        // Search: keyword vs tags, and non-premium popular paging stops after page 1
        assertTrue(PixivUrls.appSearch("#猫 #女の子", 1, 1, isPremium = false)!!.contains("search_target=exact_match_for_tags"))
        assertTrue(PixivUrls.appSearch("猫", 1, 0, isPremium = false)!!.contains("popular-preview"))
        assertEquals(null, PixivUrls.appSearch("猫", 2, 0, isPremium = false))
        assertTrue(PixivUrls.appSearch("猫", 1, 0, isPremium = true)!!.contains("popular_desc"))
        assertEquals("https://www.pixiv.net/ranking.php?mode=daily&content=illust&p=1&format=json", PixivUrls.ranking(RankingMode.DAILY, 1, null))
        // Blank dates come from ArkTS FFI calls (String? arrives as ""), must not produce "&date=".
        assertEquals("https://www.pixiv.net/ranking.php?mode=daily&content=illust&p=1&format=json", PixivUrls.ranking(RankingMode.DAILY, 1, ""))
        assertEquals(
            "https://app-api.pixiv.net/v1/illust/ranking?mode=day_r18&filter=for_android&offset=0",
            PixivUrls.r18Ranking(RankingMode.DAILY_R18, 1, ""),
        )
    }

    @Test
    fun parsesSearchInputAndRules() {
        val input = SearchQuery.parse("猫 #女の子 ＃R-18 猫")
        assertEquals(listOf("猫"), input.keywords)
        assertEquals(listOf("女の子", "R-18"), input.tags)
        assertEquals("猫", input.keywordWord)
        assertEquals("女の子 R-18", input.tagWord)
        assertEquals("#猫", SearchQuery.tagToken("猫"))
        assertEquals("#猫", SearchQuery.tagToken("＃猫"))
        assertEquals("1万+", SearchRules.bookmarkLabel(10000))
        assertEquals("不限", SearchRules.bookmarkLabel(0))
        assertTrue(SearchRules.isLastPage(19))
        assertFalse(SearchRules.isLastPage(20))
        assertEquals(10, SearchRules.pageBudget(1000, 0, 99))
        assertEquals(1, SearchRules.pageBudget(0, 0, 5))
    }

    @Test
    fun contentFilterAppliesInterlockAndMuteRules() {
        val settings = ContentFilter.applyInterlock(r18 = false, r18g = true, ai = true)
        assertTrue(settings.showR18)
        assertTrue(settings.showR18G)
        val locked = ContentFilter.applyInterlock(r18 = false, r18g = false, ai = false)
        assertFalse(locked.showR18G)

        val r18 = Illust(rank = 1, id = 1, title = "a", userName = "u", userId = 10, tags = listOf("R-18"), width = 1, height = 1, viewCount = 1, thumbUrl = "")
        val g = Illust(rank = 1, id = 2, title = "b", userName = "u", userId = 10, tags = listOf("R-18G"), width = 1, height = 1, viewCount = 1, thumbUrl = "")
        val ai = Illust(rank = 1, id = 3, title = "c", userName = "u", userId = 10, tags = emptyList(), width = 1, height = 1, viewCount = 1, thumbUrl = "", aiType = 2)
        val normal = Illust(rank = 1, id = 4, title = "d", userName = "u", userId = 20, tags = listOf("猫"), width = 1, height = 1, viewCount = 1, thumbUrl = "")

        assertFalse(ContentFilter.visible(r18, ContentSettings(showR18 = false, showR18G = false, showAi = true)))
        assertTrue(ContentFilter.visible(r18, ContentSettings(showR18 = true, showR18G = false, showAi = true)))
        assertFalse(ContentFilter.visible(g, ContentSettings(showR18 = true, showR18G = false, showAi = true)))
        assertTrue(ContentFilter.visible(g, ContentSettings(showR18 = true, showR18G = true, showAi = true)))
        assertFalse(ContentFilter.visible(ai, ContentSettings(showR18 = true, showR18G = true, showAi = false)))

        val mute = MuteRules(listOf(com.nexio.pexiov.models.MuteEntry.tag("猫")!!))
        assertFalse(ContentFilter.visible(normal, ContentSettings(showR18 = true, showR18G = true, showAi = true), mute))
    }

    @Test
    fun saveFileNameMatchesUpstream() {
        assertEquals("画师A - 标题_测试 - 123_p0", SaveFileName.base("标题:测试", "画师A", 123, 0, true))
        assertEquals("pixiv_123_p1", SaveFileName.base("任意", "任意", 123, 1, false))
        assertEquals("画师A - 标题 - 123_p0", SaveFileName.base("标题", "画师A", 123, 0, true))
        assertEquals("pixiv_p0", SaveFileName.base("", "", 0, 0, false))
        assertEquals("漫画", SaveFileName.imageSubDir(1, true))
        assertEquals("", SaveFileName.imageSubDir(1, false))
    }

    @Test
    fun authHelpersMatchUpstream() {
        assertTrue(PixivAuth.buildLoginUrl("ABC").endsWith("code_challenge=ABC&code_challenge_method=S256&client=pixiv-android"))
        assertEquals("xyz", PixivAuth.extractCode("pixiv://account.pixiv?code=xyz&state=1"))
        assertEquals(null, PixivAuth.extractCode("pixiv://account.pixiv?state=1"))
        val form = PixivAuth.encodeForm(PixivAuth.refreshTokenForm("a b"))
        assertTrue(form.contains("refresh_token=a+b"))
        assertTrue(form.contains("client_id=MOBrBDS8blbauoSck0ZfDbtuzpyT"))
        assertEquals(
            mapOf("User-Agent" to "PixivAndroidApp/5.0.234 (Android 14; Pixel 8)", "X-Client-Time" to "t", "X-Client-Hash" to "h", "App-OS" to "android", "App-OS-Version" to "14", "App-Version" to "5.0.234"),
            PixivAuth.tokenRequestHeaders("t", "h"),
        )
        assertTrue(PixivAuth.isTokenExpired(1000L, 900L))
        // expiresAt - 120s = 880000 > now 900 -> not expired
        assertFalse(PixivAuth.isTokenExpired(1_000_000L, 900L))
        val parsed = PixivAuth.parseTokenResponse(
            """{"response":{"access_token":"A","refresh_token":"R","expires_in":"3600",
                "user":{"id":"77","name":"n","account":"@acc","is_premium":"true","profile_image_urls":{"px_170x170":"https://x/a.jpg"}}}}""",
            nowMillis = 1_000_000L,
            method = "web",
        )
        assertNotNull(parsed)
        assertEquals("A", parsed.accessToken)
        assertEquals("R", parsed.refreshToken)
        assertEquals(77L, parsed.userId)
        assertEquals("acc", parsed.account["handle"])
        assertEquals("true", parsed.account["premium"])
        assertEquals(1_000_000L + 3_600_000L, parsed.account["expiresAt"]?.toLong())
    }

    @Test
    fun originalCandidatesAndUgoiraFreeHelpers() {
        val master = "https://i.pximg.net/img-master/img/2026/01/02/03/04/05/123456_p0_master1200.jpg"
        assertEquals(
            listOf(
                "https://i.pximg.net/img-original/img/2026/01/02/03/04/05/123456_p0.jpg",
                "https://i.pximg.net/img-original/img/2026/01/02/03/04/05/123456_p0.png",
                "https://i.pximg.net/img-original/img/2026/01/02/03/04/05/123456_p0.gif",
            ),
            PixivOriginal.candidates(master, 0),
        )
        assertEquals("png", PixivOriginal.guessedExtension("https://x/y.png"))
        assertEquals(emptyList(), PixivOriginal.candidates(""))
    }

    @Test
    fun invalidJsonNeverThrows() {
        assertEquals(emptyList(), PixivParsers.parseRankingWeb("not json"))
        assertEquals(emptyList(), PixivParsers.parseAppRanking(""))
        assertEquals(null, PixivParsers.parseWebIllust("{}"))
        assertEquals(emptyList(), NovelParsers.parseSearch("{\"body\":null}"))
        assertEquals("{}", PexiovJson.parseObject("null")?.toString() ?: "{}")
    }
}
