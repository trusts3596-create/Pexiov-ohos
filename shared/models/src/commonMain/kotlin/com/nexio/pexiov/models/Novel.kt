package com.nexio.pexiov.models

/** 系列引用（共用目录 / 详情解析）。 */
data class SeriesRef(
    val id: Long,
    val title: String,
    val novel: Boolean = false,
)

/** 移植自上游 `com.nexio.pixiv.data.Novel`。 */
data class Novel(
    val id: Long,
    val title: String,
    val userName: String,
    val userId: Long,
    val description: String,
    val tags: List<String>,
    /** 搜索接口给的字数（详情接口换成 [characterCount]）。 */
    val textCount: Int,
    val bookmarkCount: Int,
    val coverUrl: String,
    val createDate: String,
    val isOriginal: Boolean = false,
    val seriesId: Long? = null,
    val seriesTitle: String? = null,
    val seriesOrder: Int? = null,
    val content: String = "",
    val characterCount: Int = 0,
    val readingTime: Int = 0,
    val viewCount: Int = 0,
) {
    val seriesRef: SeriesRef?
        get() = seriesId?.takeIf { it > 0 }?.let { SeriesRef(it, seriesTitle.orEmpty(), novel = true) }

    /** 目录和搜索结果的系列字段有时比详情更完整。不同系列不能混用名称和篇序。 */
    fun withPreview(preview: Novel): Novel {
        require(id == preview.id)
        val sameSeries = seriesId == null || preview.seriesId == null || seriesId == preview.seriesId
        return copy(
            title = title.ifBlank { preview.title },
            coverUrl = coverUrl.ifBlank { preview.coverUrl },
            userId = userId.takeIf { it > 0 } ?: preview.userId,
            userName = userName.ifBlank { preview.userName },
            tags = tags.ifEmpty { preview.tags },
            seriesId = seriesId ?: preview.seriesId,
            seriesTitle = seriesTitle?.takeIf { it.isNotBlank() } ?: preview.seriesTitle?.takeIf { sameSeries },
            seriesOrder = seriesOrder ?: preview.seriesOrder?.takeIf { sameSeries },
        )
    }

    val charLabel: String
        get() {
            val count = if (characterCount > 0) characterCount else textCount
            return if (count > 0) "$count 字" else ""
        }

    val readMinutes: Int get() = readingTime / 60
}
