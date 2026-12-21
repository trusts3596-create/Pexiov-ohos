package com.nexio.pexiov.pixiv

/** 由 `img-master` 的 1200px 图反推原图地址（移植自上游 `PixivOriginal`）。 */
object PixivOriginal {

    private val MASTER = Regex(
        """/img-master/img/(\d{4}/\d{2}/\d{2}/\d{2}/\d{2}/\d{2})/(\d+)_p(\d+)_[^/]+\.(\w+)$""",
    )

    /** 按 jpg → png → gif 的顺序返回候选原图地址；解析不出来时退回原 URL。 */
    fun candidates(masterUrl: String, index: Int = 0): List<String> {
        if (masterUrl.isEmpty()) return emptyList()
        val match = MASTER.find(masterUrl) ?: return listOf(masterUrl)
        val path = match.groupValues[1]
        val id = match.groupValues[2]
        val page = if (index >= 0) index else match.groupValues[3].toIntOrNull() ?: 0
        return listOf("jpg", "png", "gif").map { ext ->
            "https://i.pximg.net/img-original/img/$path/${id}_p$page.$ext"
        }
    }

    fun guessedExtension(url: String): String =
        url.substringAfterLast('.', "jpg").lowercase()
}
