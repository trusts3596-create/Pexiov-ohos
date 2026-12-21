package com.nexio.pexiov.models

/**
 * 保存文件命名：`画师 - 标题 - id_p页`（移植自上游 `SaveFileName`）。
 * 空字段自动省略；非法字符统一换成下划线，每段限长 48 字。
 */
object SaveFileName {
    private val illegal = Regex("[\\\\/:*?\"<>|\\u0000-\\u001F]")
    private val spaces = Regex("\\s+")

    fun base(
        title: String,
        userName: String,
        id: Long,
        page: Int,
        renamed: Boolean = true,
    ): String {
        if (!renamed) return if (id > 0) "pixiv_${id}_p$page" else "pixiv_p$page"
        val parts = buildList {
            clean(userName).takeIf { it.isNotEmpty() }?.let(::add)
            clean(title).takeIf { it.isNotEmpty() }?.let(::add)
            add(if (id > 0) "${id}_p$page" else "p$page")
        }
        return parts.joinToString(" - ")
    }

    fun typeFolder(type: Int): String = when (type) {
        1 -> "漫画"
        2 -> "动图"
        else -> "插画"
    }

    fun imageSubDir(type: Int, byType: Boolean): String = if (byType) typeFolder(type) else ""

    private fun clean(raw: String): String =
        spaces.replace(illegal.replace(raw.trim(), "_"), " ").trim().take(48)
}
