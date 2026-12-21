package com.nexio.pexiov.pixiv

/**
 * 搜索输入解析：默认关键词搜索；以 `#`（或全角 `＃`）开头的词是标签，可写多个做标签搜索。
 * 例：`猫 部屋` 关键词搜索，`#猫 #女の子` 两个标签同时满足，`猫 #女の子` 关键词 + 标签。
 * 移植自上游 `SearchQuery`。
 */
data class SearchInput(
    val keywords: List<String>,
    val tags: List<String>,
) {
    val hasKeywords: Boolean get() = keywords.isNotEmpty()
    val hasTags: Boolean get() = tags.isNotEmpty()
    val isEmpty: Boolean get() = keywords.isEmpty() && tags.isEmpty()
    val isKeywordOnly: Boolean get() = hasKeywords && !hasTags
    val isTagOnly: Boolean get() = hasTags && !hasKeywords
    val isMixed: Boolean get() = hasKeywords && hasTags
    val keywordWord: String get() = keywords.joinToString(" ")
    val tagWord: String get() = tags.joinToString(" ")
    val word: String get() = (keywords + tags).joinToString(" ")
}

object SearchQuery {
    fun parse(raw: String): SearchInput {
        val keywords = mutableListOf<String>()
        val tags = mutableListOf<String>()
        val seenKeywords = HashSet<String>()
        val seenTags = HashSet<String>()
        tokens(raw).forEach { token ->
            val first = token.first()
            if (first == '#' || first == '＃') {
                val tag = token.trimStart('#', '＃')
                if (tag.isNotEmpty() && seenTags.add(tag.lowercase())) tags.add(tag)
            } else if (seenKeywords.add(token.lowercase())) {
                keywords.add(token)
            }
        }
        return SearchInput(keywords, tags)
    }

    /** 把标签名转成搜索词里的标签写法（半角 `#`）。 */
    fun tagToken(tag: String): String {
        val name = tag.trim()
        if (name.isEmpty()) return ""
        if (name.startsWith("#") || name.startsWith("＃")) {
            val rest = name.trimStart('#', '＃')
            return if (rest.isEmpty()) "" else "#$rest"
        }
        return "#$name"
    }

    private fun tokens(raw: String): List<String> {
        val out = mutableListOf<String>()
        val sb = StringBuilder()
        raw.forEach { ch ->
            if (ch.isWhitespace()) {
                if (sb.isNotEmpty()) {
                    out.add(sb.toString())
                    sb.clear()
                }
            } else {
                sb.append(ch)
            }
        }
        if (sb.isNotEmpty()) out.add(sb.toString())
        return out
    }
}
