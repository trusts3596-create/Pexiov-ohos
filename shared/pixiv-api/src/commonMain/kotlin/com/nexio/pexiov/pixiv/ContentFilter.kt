package com.nexio.pexiov.pixiv

import com.nexio.pexiov.models.Illust
import com.nexio.pexiov.models.MuteRules

/** 内容过滤设置（对应上游 AppSettings 中参与过滤的三个开关）。 */
data class ContentSettings(
    val showR18: Boolean = false,
    val showR18G: Boolean = false,
    val showAi: Boolean = true,
)

/**
 * 三态内容过滤：R-18 / R-18G / AI 各一个开关，列表渲染前统一过一遍。
 * 语义是「允许显示」；R-18G 属于 R-18 的子集，设置层做互锁（开 G 自动开 R，关 R 自动关 G）。
 * 移植自上游 `ContentFilter`。
 */
object ContentFilter {

    fun visible(illust: Illust, settings: ContentSettings, mute: MuteRules = MuteRules()): Boolean {
        if (mute.hidden(illust.id, illust.userId, illust.tags)) return false
        if (illust.aiType == 2 && !settings.showAi) return false
        val rating = ratingOf(illust)
        if (rating >= 1 && !settings.showR18) return false
        if (rating >= 2 && !settings.showR18G) return false
        return true
    }

    fun ratingOf(illust: Illust): Int {
        if (illust.xRestrict > 0) return illust.xRestrict
        if (illust.tags.any { it.equals("R-18G", ignoreCase = true) }) return 2
        if (illust.tags.any { it.equals("R-18", ignoreCase = true) }) return 1
        return 0
    }

    fun visible(list: List<Illust>, settings: ContentSettings, mute: MuteRules = MuteRules()): List<Illust> =
        list.filter { visible(it, settings, mute) }

    /** 设置层互锁：开 R-18G 自动开 R-18；关 R-18 自动关 R-18G。 */
    fun applyInterlock(r18: Boolean, r18g: Boolean, ai: Boolean): ContentSettings {
        val effectiveR18 = r18 || r18g
        val effectiveR18g = r18g && effectiveR18
        return ContentSettings(showR18 = effectiveR18, showR18G = effectiveR18g, showAi = ai)
    }
}
