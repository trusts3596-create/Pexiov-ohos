package com.nexio.pexiov.pixiv

import com.nexio.pexiov.models.Illust

/**
 * 搜索筛选 / 翻页的纯规则（移植自上游 `SearchRules`）。
 */
object SearchRules {

    const val MIN_PAGE_SIZE: Int = 20

    /** 收藏数门槛选项，0 = 不限；最大到十万级。 */
    val BOOKMARK_LEVELS: List<Int> = listOf(0, 250, 500, 1000, 5000, 10000, 50000, 100000)

    fun bookmarkLabel(level: Int): String = when {
        level <= 0 -> "不限"
        level % 10000 == 0 -> "${level / 10000}万+"
        level >= 10000 -> "${level / 1000}千+"
        else -> "$level+"
    }

    fun matches(
        illust: Illust,
        minBookmarks: Int,
        minViews: Int,
        requiredTags: List<String> = emptyList(),
    ): Boolean {
        if (illust.bookmarkCount < minBookmarks || illust.viewCount < minViews) return false
        if (requiredTags.isEmpty()) return true
        val own = illust.tags.map { it.lowercase() }.toSet()
        return requiredTags.all { it.lowercase() in own }
    }

    fun pageBudget(minBookmarks: Int, minViews: Int, requested: Int, hasTagFilter: Boolean = false): Int =
        if (minBookmarks > 0 || minViews > 0 || hasTagFilter) requested.coerceIn(1, 10) else 1

    fun appendFiltered(
        out: MutableList<Illust>,
        seen: MutableSet<Long>,
        batch: List<Illust>,
        minBookmarks: Int,
        minViews: Int,
        requiredTags: List<String> = emptyList(),
    ): Int {
        var added = 0
        batch.forEach { item ->
            if (matches(item, minBookmarks, minViews, requiredTags) && seen.add(item.id)) {
                out.add(item)
                added += 1
            }
        }
        return added
    }

    fun isLastPage(batchSize: Int): Boolean = batchSize < MIN_PAGE_SIZE
}
