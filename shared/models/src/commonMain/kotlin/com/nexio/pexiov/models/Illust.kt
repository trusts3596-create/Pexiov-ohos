package com.nexio.pexiov.models

/**
 * Ported from upstream `com.nexio.pixiv.data.Illust` (1.6.119).
 * Field names and defaults match the Android model so the response parsing behavior stays compatible.
 */
data class Illust(
    val rank: Int,
    val id: Long,
    val title: String,
    val userName: String,
    val userId: Long,
    val tags: List<String>,
    val width: Int,
    val height: Int,
    val viewCount: Int,
    val thumbUrl: String,
    val bookmarkCount: Int = 0,
    /** 作品类型：0 插画、1 漫画、2 动图（app-api `illustType`）。 */
    val type: Int = 0,
    /** 总页数，多页漫画 > 1。 */
    val pageCount: Int = 1,
    /** 点赞数（只有网页 `ajax/illust/{id}` 给，app-api 恒 0）。 */
    val likeCount: Int = 0,
    /** 发布时间 ISO8601（`createDate`）。 */
    val createDate: String = "",
    /** 年龄分级：0 全年龄、1 R-18、2 R-18G（`xRestrict`）。 */
    val xRestrict: Int = 0,
    /** AI 生成标记：1 非 AI、2 AI 生成（`aiType`）。 */
    val aiType: Int = 0,
    val comment: String = "",
    val seriesId: Long = 0L,
    val seriesTitle: String = "",
    val seriesOrder: Int = 0,
    val seriesPrevId: Long = 0L,
    val seriesNextId: Long = 0L,
    val tagTranslations: Map<String, String> = emptyMap(),
) {
    val isManga: Boolean get() = type == 1
    val isUgoira: Boolean get() = type == 2

    val typeLabel: String
        get() = when (type) {
            1 -> "漫画"
            2 -> "动图"
            else -> "插画"
        }

    val createDateLabel: String
        get() = createDate.take(10).takeIf { it.length == 10 } ?: ""

    val seriesLabel: String?
        get() = if (seriesId == 0L) null else {
            val name = seriesTitle.ifBlank { "连载" }
            if (seriesOrder > 0) "系列「$name」第 $seriesOrder 话" else "系列「$name」"
        }

    val ratingLabel: String?
        get() = when (xRestrict) {
            1 -> "R-18"
            2 -> "R-18G"
            else -> null
        }

    val pageLabel: String? get() = pageCount.takeIf { it > 1 }?.let { "${it}P" }

    fun pageUrl(index: Int, thumb: Boolean = false): String {
        val base = if (thumb) coverUrl else masterUrl
        if (index <= 0 || base.isEmpty()) return base
        return base.replaceFirst(Regex("_p\\d+_"), "_p${index}_")
    }

    /** 列表 / 缩略条用的等比小图（540 长边，由服务端缩放）。 */
    val coverUrl: String
        get() = if (masterUrl.isEmpty()) {
            thumbUrl
        } else {
            masterUrl.replace("/img-master/", "/c/540x540_70/img-master/")
        }

    val pageUrls: List<String>
        get() = (0 until pageCount.coerceAtLeast(1)).map { pageUrl(it) }

    /** 等比完整图（1200px 长边）。处理裁剪段、custom-thumb、方图后缀三件事。 */
    val masterUrl: String
        get() {
            val parts = thumbUrl.split("/")
            val noCrop = if (parts.size > 5 && parts[3] == "c" && parts[4].contains("x")) {
                (parts.subList(0, 3) + parts.subList(5, parts.size)).joinToString("/")
            } else {
                thumbUrl
            }
            return noCrop
                .replace("/custom-thumb/", "/img-master/")
                .replace(Regex("_(square|custom)1200(\\.\\w+)$"), "_master1200$2")
        }
}

/** 一次推荐 / 搜索批量：本页作品 + 下一页地址（响应 next_url，为空表示到底）。 */
data class RecommendBatch(
    val items: List<Illust>,
    val nextUrl: String?,
)

data class SearchBatch(
    val items: List<Illust>,
    val nextPage: Int,
    val endReached: Boolean,
    val nextUrl: String? = null,
)

/** 推荐标签：标签名 + 代表缩略图 + 该标签热度最高作品的收藏数。 */
data class RecommendedTag(
    val tag: String,
    val thumbUrl: String,
    val bookmarkCount: Int,
)

enum class RankingMode(val apiValue: String, val label: String, val r18: Boolean = false) {
    DAILY("daily", "日排行"),
    WEEKLY("weekly", "周排行"),
    MONTHLY("monthly", "月排行"),
    ROOKIE("rookie", "新人"),
    ORIGINAL("original", "原创"),
    MALE("male", "男性向"),
    FEMALE("female", "女性向"),
    DAILY_R18("daily_r18", "日", r18 = true),
    WEEKLY_R18("weekly_r18", "周", r18 = true),
    MALE_R18("male_r18", "男性向", r18 = true),
    FEMALE_R18("female_r18", "女性向", r18 = true);

    companion object {
        fun fromApiValue(value: String): RankingMode? = entries.firstOrNull { it.apiValue == value }
    }
}
