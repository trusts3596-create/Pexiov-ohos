package com.nexio.pexiov.pixiv

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.objOrNull
import com.nexio.pexiov.core.stringOrEmpty
import kotlinx.serialization.json.JsonObject

/**
 * pixiv OAuth 的纯逻辑部分（移植自上游 `AuthManager`，Android 存储 / OkHttp / WebView 由鸿蒙侧实现）。
 * 客户端凭据来自 Pixiv Android 客户端公开常量（与上游一致）。
 */
object PixivAuth {

    const val CLIENT_ID: String = "MOBrBDS8blbauoSck0ZfDbtuzpyT"
    const val CLIENT_SECRET: String = "lsACyCD94FhDUtGTXi3QzcFE2uU1hqtDaKeqrdwj"
    const val HASH_SALT: String = "28c1fdd170a5204386cb1313c7077b34f83e4aaf4aa829ce78c231e05b0bae2c"
    const val REDIRECT_URI: String = "https://app-api.pixiv.net/web/v1/users/auth/pixiv/callback"
    const val LOGIN_CALLBACK_SCHEME: String = "pixiv"
    const val USER_AGENT: String = PixivUrls.USER_AGENT_APP

    val LOGIN_URL_PREFIX: String =
        "https://app-api.pixiv.net/web/v1/login?code_challenge="

    /** WebView 登录地址（code_challenge 由 ArkTS 侧 SHA-256 + BASE64URL 计算后传入）。 */
    fun buildLoginUrl(codeChallenge: String): String =
        "${LOGIN_URL_PREFIX}${codeChallenge}&code_challenge_method=S256&client=pixiv-android"

    /** 截获 `pixiv://...?code=xxx` 回调中的 code。 */
    fun extractCode(callbackUrl: String): String? {
        val query = callbackUrl.substringAfter('?', "")
        if (query.isEmpty()) return null
        return query.split('&').firstNotNullOfOrNull { pair ->
            val key = pair.substringBefore('=', "")
            val value = pair.substringAfter('=', "")
            if (key == "code" && value.isNotBlank()) value else null
        }
    }

    /** `authorization_code` 换令牌的表单字段。 */
    fun exchangeCodeForm(code: String, codeVerifier: String): Map<String, String> = linkedMapOf(
        "code" to code,
        "code_verifier" to codeVerifier,
        "grant_type" to "authorization_code",
        "client_id" to CLIENT_ID,
        "client_secret" to CLIENT_SECRET,
        "redirect_uri" to REDIRECT_URI,
        "include_policy" to "true",
    )

    /** `refresh_token` 续期的表单字段。 */
    fun refreshTokenForm(refreshToken: String): Map<String, String> = linkedMapOf(
        "grant_type" to "refresh_token",
        "refresh_token" to refreshToken,
        "client_id" to CLIENT_ID,
        "client_secret" to CLIENT_SECRET,
        "include_policy" to "true",
    )

    /** OAuth 换令牌请求头；`clientTime` 为 `yyyy-MM-dd'T'HH:mm:ss+00:00`（UTC），`hash` 为 md5(time + HASH_SALT)。 */
    fun tokenRequestHeaders(clientTime: String, clientHash: String): Map<String, String> = linkedMapOf(
        "User-Agent" to USER_AGENT,
        "X-Client-Time" to clientTime,
        "X-Client-Hash" to clientHash,
        "App-OS" to "android",
        "App-OS-Version" to "14",
        "App-Version" to "5.0.234",
    )

    /** 令牌响应解析结果。 */
    data class TokenResult(
        val accessToken: String,
        val refreshToken: String,
        val expiresIn: Long,
        val userId: Long,
        val userName: String,
        val userAvatar: String,
        val account: Map<String, String>,
    )

    /** 解析 OAuth 响应；结构不符返回 null（不抛异常）。 */
    fun parseTokenResponse(body: String, nowMillis: Long, method: String, previousAccount: Map<String, String> = emptyMap()): TokenResult? {
        val json = PexiovJson.parseObject(body) ?: return null
        val root = json.objOrNull("response") ?: json
        val access = root.stringOrEmpty("access_token")
        val refresh = root.stringOrEmpty("refresh_token")
        val user = root.objOrNull("user") ?: return null
        val id = user.stringOrEmpty("id").toLongOrNull() ?: return null
        if (access.isBlank() || refresh.isBlank() || id <= 0) return null
        val name = user.stringOrEmpty("name")
        val images = user.objOrNull("profile_image_urls")
        val avatar = images?.stringOrEmpty("px_170x170").orEmpty().ifBlank { images?.stringOrEmpty("medium").orEmpty() }
        val expiresIn = root.stringOrEmpty("expires_in").toLongOrNull() ?: 3600L
        val expiresAt = nowMillis + expiresIn * 1000L
        val account = PixivParsers.parseAccountInfo(user, expiresAt, method, previousAccount)
        return TokenResult(access, refresh, expiresIn, id, name, avatar, account)
    }

    /** pixiv 表单编码（`application/x-www-form-urlencoded`），顺序与上游 FormBody 一致。 */
    fun encodeForm(fields: Map<String, String>): String =
        fields.entries.joinToString("&") { "${PixivUrls.encode(it.key)}=${PixivUrls.encode(it.value)}" }

    fun isTokenExpired(expiresAt: Long, nowMillis: Long): Boolean = nowMillis >= expiresAt - 120_000L

    @Suppress("unused")
    private fun unused(obj: JsonObject): JsonObject = obj
}
