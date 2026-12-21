@file:OptIn(ExperimentalNativeApi::class)

package com.nexio.pexiov.bridge

import com.nexio.pexiov.core.CoreInfo
import com.nexio.pexiov.download.DownloadState
import com.nexio.pexiov.download.DownloadStoreCodec
import com.nexio.pexiov.models.SaveFileName
import com.nexio.pexiov.pixiv.ContentFilter
import com.nexio.pexiov.pixiv.PixivAuth
import com.nexio.pexiov.pixiv.PixivOriginal
import com.nexio.pexiov.pixiv.PixivUrls
import com.nexio.pexiov.pixiv.SearchQuery
import com.nexio.pexiov.repository.PixivRequests
import com.nexio.pexiov.repository.PixivResponses
import com.nexio.pexiov.translation.TranslationEngine
import com.nexio.pexiov.translation.TranslationFailure
import com.nexio.pexiov.translation.TranslationResponse
import com.nexio.pexiov.translation.TranslationRules
import kotlinx.cinterop.ByteVar
import kotlinx.cinterop.CPointer
import kotlinx.cinterop.toKString
import kotlin.experimental.ExperimentalNativeApi
import kotlinx.coroutines.initMainHandler
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import org.cpf.kotlin.akinterop.OhosFFIContext
import org.cpf.kotlin.akinterop.annotation.KNExportClass
import org.cpf.kotlin.akinterop.annotation.KNExportFunction
import org.cpf.kotlin.akinterop.generated.registerKNExports
import platform.ArkTS.ArkTS_Napi_NativeModule.napi_env
import platform.ArkTS.ArkTS_Napi_NativeModule.napi_value

/**
 * Bridge entry called by libentry.so (C++ NAPI shim) via dlsym("org_cpf_kotlin_akinterop_register").
 */
@CName("org_cpf_kotlin_akinterop_register")
fun registerAkInterop(
    env: napi_env,
    exports: napi_value,
    bundleName: CPointer<ByteVar>,
    moduleName: CPointer<ByteVar>,
) {
    initMainHandler(env)
    OhosFFIContext.init(env, exports, bundleName.toKString(), moduleName.toKString())
    registerKNExports(env, exports)
}

/** 桥接自检：返回共享核心版本。 */
@KNExportFunction
fun sharedCoreVersion(): String = CoreInfo.SHARED_VERSION

/**
 * ArkTS -> Kotlin facade.
 *
 * 约定：方法参数与返回值只使用 String / Int / Boolean / Double，批量数据以 JSON 字符串传递，
 * 以规避 FFI 类型映射限制并保持跨工具链版本稳定。ID 使用 Int（pixiv 作品/用户 ID 远小于 2^31）。
 */
@KNExportClass(name = "PexiovCore", exportAll = true)
class PexiovCore {

    private fun parseRequest(json: String): String = json

    // ---------- 认证 / OAuth ----------

    fun loginUrl(codeChallenge: String): String = PixivAuth.buildLoginUrl(codeChallenge)

    fun extractAuthCode(callbackUrl: String): String = PixivAuth.extractCode(callbackUrl) ?: ""

    fun tokenExchangeRequest(code: String, codeVerifier: String, clientTime: String, clientHash: String): String =
        PixivRequests.tokenExchange(code, codeVerifier, clientTime, clientHash).toJson()

    fun tokenRefreshRequest(refreshToken: String, clientTime: String, clientHash: String): String =
        PixivRequests.tokenRefresh(refreshToken, clientTime, clientHash).toJson()

    fun isTokenExpired(expiresAt: Double, nowMillis: Double): Boolean = PixivAuth.isTokenExpired(expiresAt.toLong(), nowMillis.toLong())

    // ---------- 请求构造 ----------

    fun rankingRequest(mode: String, page: Int, date: String?): String =
        PixivRequests.ranking(mode, page, date).toJson()

    fun rankingR18Request(mode: String, page: Int, date: String?, accessToken: String): String =
        PixivRequests.rankingR18(mode, page, date, accessToken).toJson()

    fun recommendedRequest(nextUrl: String?, accessToken: String): String =
        PixivRequests.recommended(nextUrl, accessToken).toJson()

    fun relatedRequest(illustId: Int, accessToken: String?): String =
        PixivRequests.related(illustId.toLong(), accessToken).toJson()

    fun searchRequest(
        query: String,
        page: Int,
        sort: Int,
        startDate: String?,
        endDate: String?,
        accessToken: String?,
        isPremium: Boolean,
        nextUrl: String?,
    ): String = PixivRequests.search(query, page, sort, startDate, endDate, accessToken, isPremium, nextUrl)?.toJson() ?: ""

    fun novelSearchRequest(query: String, page: Int): String = PixivRequests.novelSearch(query, page).toJson()

    fun illustDetailRequest(illustId: Int): String = PixivRequests.illustDetail(illustId.toLong()).toJson()

    fun novelDetailRequest(novelId: Int): String = PixivRequests.novelDetail(novelId.toLong()).toJson()

    fun userInfoRequest(userId: Int): String = PixivRequests.userInfo(userId.toLong()).toJson()

    fun userWorkIdsRequest(userId: Int): String = PixivRequests.userWorkIds(userId.toLong()).toJson()

    fun userWorksRequest(userId: Int, idsQuery: String): String = PixivRequests.userWorks(userId.toLong(), idsQuery).toJson()

    fun tagInfoRequest(tag: String): String = PixivRequests.tagInfo(tag).toJson()

    fun searchUsersRequest(query: String, accessToken: String): String = PixivRequests.searchUsers(query, accessToken).toJson()

    fun trendingTagsRequest(accessToken: String?): String = PixivRequests.trendingTags(accessToken).toJson()

    fun followingRequest(owner: Int, visibility: String, offset: Int, accessToken: String): String =
        PixivRequests.following(owner.toLong(), visibility, offset, accessToken).toJson()

    fun bookmarksRequest(userId: Int, accessToken: String): String =
        PixivRequests.bookmarks(userId.toLong(), accessToken).toJson()

    fun followDetailRequest(userId: Int, accessToken: String): String =
        PixivRequests.followDetail(userId.toLong(), accessToken).toJson()

    fun followChangeRequest(userId: Int, follow: Boolean, accessToken: String): String =
        PixivRequests.followChange(userId.toLong(), follow, accessToken).toJson()

    fun userDetailRequest(userId: Int, accessToken: String): String =
        PixivRequests.userDetail(userId.toLong(), accessToken).toJson()

    fun bookmarkDetailRequest(illustId: Int, accessToken: String): String =
        PixivRequests.bookmarkDetail(illustId.toLong(), accessToken).toJson()

    /** visibility 为空字符串表示删除收藏。 */
    fun bookmarkChangeRequest(illustId: Int, accessToken: String, visibility: String, tags: String): String {
        val list = if (tags.isBlank()) emptyList() else tags.split(' ').filter { it.isNotBlank() }
        return PixivRequests.bookmarkChange(illustId.toLong(), accessToken, visibility.ifBlank { null }, list).toJson()
    }

    fun imageRequest(url: String): String = PixivRequests.image(url).toJson()

    // ---------- 响应解析 ----------

    fun parseResponse(op: String, body: String, argsJson: String): String = PixivResponses.parse(op, body, argsJson)

    fun parseSearchInput(raw: String): String = PixivResponses.parseSearchInput(raw)

    fun filterIllusts(illustsJson: String, settingsJson: String, muteJson: String): String =
        PixivResponses.filterIllusts(illustsJson, settingsJson, muteJson)

    fun filterIllustsWithRules(
        illustsJson: String,
        settingsJson: String,
        muteJson: String,
        minBookmarks: Int,
        minViews: Int,
        requiredTagsCsv: String,
    ): String {
        val tags = if (requiredTagsCsv.isBlank()) emptyList() else requiredTagsCsv.split(',').filter { it.isNotBlank() }
        return PixivResponses.filterIllustsWithRules(illustsJson, settingsJson, muteJson, minBookmarks, minViews, tags)
    }

    fun applyContentInterlock(r18: Boolean, r18g: Boolean, ai: Boolean): String {
        val s = ContentFilter.applyInterlock(r18, r18g, ai)
        return buildJsonObject {
            put("r18", s.showR18)
            put("r18g", s.showR18G)
            put("showAi", s.showAi)
        }.toString()
    }

    fun searchQueryTagToken(tag: String): String = SearchQuery.tagToken(tag)

    fun originalImageCandidates(masterUrl: String, index: Int): String =
        JsonArray(PixivOriginal.candidates(masterUrl, index).map { JsonPrimitive(it) }).toString()

    // ---------- 文件命名 / 下载状态 ----------

    fun saveFileNameBase(title: String, userName: String, illustId: Int, page: Int, renamed: Boolean): String =
        SaveFileName.base(title, userName, illustId.toLong(), page, renamed)

    fun saveImageSubDir(type: Int, byType: Boolean): String = SaveFileName.imageSubDir(type, byType)

    /** 入队：stateJson 为 DownloadStore 格式，requestsJson 为 DownloadPage 数组。 */
    fun downloadEnqueue(stateJson: String, requestsJson: String): String {
        val state = DownloadStoreCodec.decode(stateJson)
        val array = runCatching { Json.parseToJsonElement(requestsJson) as? JsonArray }.getOrNull() ?: return DownloadStoreCodec.encode(state)
        val requests = array.mapNotNull { item ->
            val o = item as? kotlinx.serialization.json.JsonObject ?: return@mapNotNull null
            val id = (o["id"] as? JsonPrimitive)?.content?.toLongOrNull() ?: 0L
            val index = (o["index"] as? JsonPrimitive)?.content?.toIntOrNull() ?: -1
            com.nexio.pexiov.download.DownloadPage(
                id = id,
                index = index,
                title = (o["title"] as? JsonPrimitive)?.content.orEmpty(),
                url = (o["url"] as? JsonPrimitive)?.content.orEmpty(),
                base = (o["base"] as? JsonPrimitive)?.content.orEmpty(),
                dir = (o["dir"] as? JsonPrimitive)?.content.orEmpty(),
            )
        }
        return DownloadStoreCodec.encode(state.enqueue(requests))
    }

    fun downloadRetry(stateJson: String, key: String?): String =
        DownloadStoreCodec.encode(DownloadStoreCodec.decode(stateJson).retry(key))

    fun downloadClearCompleted(stateJson: String): String =
        DownloadStoreCodec.encode(DownloadStoreCodec.decode(stateJson).clearCompleted())

    fun downloadSetPaused(stateJson: String, paused: Boolean): String {
        val state = DownloadStoreCodec.decode(stateJson).copy(paused = paused)
        return DownloadStoreCodec.encode(state)
    }

    fun downloadMarkPage(stateJson: String, key: String, saved: Boolean, failure: String?): String {
        val state = DownloadStoreCodec.decode(stateJson)
        val page = state.pages.firstOrNull { it.key == key } ?: return stateJson
        val failureText: String? = failure
        return DownloadStoreCodec.encode(state.replace(page.copy(saved = saved, failure = failureText?.takeIf { it.isNotBlank() })))
    }

    fun downloadNextWaitingKey(stateJson: String): String =
        DownloadStoreCodec.decode(stateJson).nextWaiting()?.key ?: ""

    fun downloadPageInfo(stateJson: String, key: String): String {
        val page = DownloadStoreCodec.decode(stateJson).pages.firstOrNull { it.key == key } ?: return ""
        return buildJsonObject {
            put("key", page.key)
            put("url", page.url)
            put("dir", page.dir)
            put("base", page.base)
            put("index", page.index)
        }.toString()
    }

    // ---------- AI 翻译 ----------

    fun translationEngineInfo(endpoint: String, key: String, model: String, noThinking: Boolean, ollama: Boolean): String {
        val engine = TranslationEngine(endpoint, key, model, noThinking, ollama)
        return buildJsonObject {
            put("chatUrl", engine.chatUrl)
            put("modelsUrl", engine.modelsUrl)
            put("deepSeek", engine.deepSeek)
            put("ready", engine.ready)
        }.toString()
    }

    fun translationRequestBody(
        endpoint: String,
        key: String,
        model: String,
        noThinking: Boolean,
        ollama: Boolean,
        targetLang: String,
        rules: String,
        text: String,
    ): String {
        val engine = TranslationEngine(endpoint, key, model, noThinking, ollama)
        return engine.requestBody(TranslationRules.prompt(targetLang, rules), text)
    }

    /** 成功返回译文；失败返回以 ERROR: 开头的错误文本（对应上游 TranslationFailure.message）。 */
    fun translationContent(body: String, ollama: Boolean): String = try {
        TranslationResponse.content(body, ollama)
    } catch (failure: TranslationFailure) {
        "ERROR:${failure.issue.label}|${failure.message}"
    }

    fun translationHttpError(code: Int, body: String): String = TranslationResponse.httpError(code, body).message ?: ""

    fun translationRulesNormalize(text: String): String = TranslationRules.normalize(text)

    /** 返回 JSON：{ candidates: [..] }。 */
    fun pixivStaticInfo(): String = buildJsonObject {
        put("clientId", PixivAuth.CLIENT_ID)
        put("upstreamVersion", CoreInfo.UPSTREAM_VERSION_NAME)
        put("sharedVersion", CoreInfo.SHARED_VERSION)
        put("imageReferer", PixivUrls.IMAGE_REFERER)
    }.toString()

    @Suppress("unused")
    private fun unusedArray(): JsonArray = buildJsonArray { }
}
