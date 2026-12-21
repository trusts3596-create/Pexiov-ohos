package com.nexio.pexiov.models

/** 固定存储标记，避免混淆后枚举名变化（与上游一致）。 */
enum class MuteKind(val code: String) {
    USER("user"), TAG("tag"), WORK("work"), NOVEL("novel");

    companion object {
        fun fromCode(code: String): MuteKind? = entries.firstOrNull { it.code == code }
    }
}

data class MuteEntry(val kind: MuteKind, val value: String, val label: String) {
    val key: String get() = "${kind.code}:$value"

    companion object {
        fun user(id: Long, name: String): MuteEntry? = create(MuteKind.USER, id.toString(), name)
        fun work(id: Long, title: String): MuteEntry? = create(MuteKind.WORK, id.toString(), title)
        fun novel(id: Long, title: String): MuteEntry? = create(MuteKind.NOVEL, id.toString(), title)
        fun tag(name: String): MuteEntry? = create(MuteKind.TAG, name, name)

        fun create(kind: MuteKind, raw: String, label: String): MuteEntry? {
            val value = when (kind) {
                MuteKind.TAG -> raw.trim().lowercase().ifEmpty { return null }
                else -> raw.trim().toLongOrNull()?.takeIf { it > 0 }?.toString() ?: return null
            }
            val display = if (kind == MuteKind.TAG && label.trim().lowercase() != value) raw else label
            return MuteEntry(kind, value, display.trim().ifEmpty { value })
        }
    }
}

/** 屏蔽规则索引；只在规则变动时重建。小说与插画的数字 ID 分属不同空间。 */
class MuteRules(val entries: List<MuteEntry> = emptyList()) {
    private val users = entries.filter { it.kind == MuteKind.USER }.mapTo(hashSetOf()) { it.value.toLong() }
    private val works = entries.filter { it.kind == MuteKind.WORK }.mapTo(hashSetOf()) { it.value.toLong() }
    private val novels = entries.filter { it.kind == MuteKind.NOVEL }.mapTo(hashSetOf()) { it.value.toLong() }
    private val tags = entries.filter { it.kind == MuteKind.TAG }.mapTo(hashSetOf()) { it.value }

    fun hiddenUser(id: Long): Boolean = id in users
    fun hiddenTag(name: String): Boolean = tags.isNotEmpty() && name.trim().lowercase() in tags
    fun hidden(id: Long, userId: Long, tags: List<String>, novel: Boolean = false): Boolean =
        id in (if (novel) novels else works) || userId in users ||
            (this.tags.isNotEmpty() && tags.any(::hiddenTag))

    fun contains(entry: MuteEntry): Boolean = when (entry.kind) {
        MuteKind.USER -> entry.value.toLong() in users
        MuteKind.WORK -> entry.value.toLong() in works
        MuteKind.NOVEL -> entry.value.toLong() in novels
        MuteKind.TAG -> entry.value in tags
    }

    fun update(entry: MuteEntry, muted: Boolean): MuteRules {
        if (contains(entry) == muted) return this
        return MuteRules(if (muted) listOf(entry) + entries else entries.filterNot { it.key == entry.key })
    }
}
