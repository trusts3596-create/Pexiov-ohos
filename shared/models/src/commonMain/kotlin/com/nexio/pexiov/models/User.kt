package com.nexio.pexiov.models

/** 搜索到的画师。 */
data class PixivUser(
    val userId: Long,
    val name: String,
    val avatarUrl: String = "",
) {
    val profileUrl: String get() = "https://www.pixiv.net/users/$userId"
}

/** 画师主页用的资料（网页 `ajax/user/{id}?full=1`）。 */
data class UserProfile(
    val userId: Long,
    val name: String,
    val avatarUrl: String,
    val comment: String,
    val isFollowed: Boolean,
    val following: Int,
    val illustCount: Int = 0,
)

/** 标签信息（pixpedia 简介 + 官方封面），移植自上游 `TagInfo`。 */
data class TagInfo(
    val tag: String,
    val abstract: String = "",
    val coverUrl: String = "",
    val hasPixpedia: Boolean = false,
    val translation: String = "",
    val yomigana: String = "",
    val romaji: String = "",
    val description: String = "",
    val siblings: List<String> = emptyList(),
    val children: List<String> = emptyList(),
    val parentTag: String = "",
    val translationLang: String = "",
)

/** 账号资料（仅取自 OAuth 响应，缺失时不猜测权限）。 */
data class AccountInfo(
    val handle: String = "",
    val email: String = "",
    val verified: Boolean? = null,
    val rating: Int? = null,
    val premium: Boolean? = null,
    val expiresAt: Long = 0L,
    val method: String = "",
) {
    val maskedEmail: String
        get() = if (email.contains('@')) "••••••••@${email.substringAfterLast('@')}" else ""
}
