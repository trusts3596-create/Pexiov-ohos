package com.nexio.pexiov.pixiv

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.arrayOrNull
import com.nexio.pexiov.core.intOrZero
import com.nexio.pexiov.core.longOrZero
import com.nexio.pexiov.core.objOrNull
import com.nexio.pexiov.core.stringOrEmpty
import com.nexio.pexiov.models.Novel
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * 小说接口的纯解析函数（移植自上游 `NovelParsers`）。
 * 搜索：`ajax/search/novels/{word}` 的 `body.novel.data`；
 * 详情：`ajax/novel/{id}` 的 `body`（正文在 `content`，不是 `text`）。
 */
object NovelParsers {

    fun parseSearch(body: String): List<Novel> {
        val root = PexiovJson.parseObject(body) ?: return emptyList()
        val data = root.objOrNull("body")?.objOrNull("novel")?.arrayOrNull("data") ?: return emptyList()
        return data.mapIndexedNotNull { index, element ->
            val obj = element as? JsonObject ?: return@mapIndexedNotNull null
            parseItem(obj)
        }
    }

    fun parseDetail(body: String): Novel? {
        val root = PexiovJson.parseObject(body) ?: return null
        val obj = root.objOrNull("body") ?: return null
        val base = parseItem(obj) ?: return null
        val series = obj.objOrNull("seriesNavData")
        return base.copy(
            description = cleanText(obj.stringOrEmpty("description")),
            content = obj.stringOrEmpty("content"),
            characterCount = obj.intOrZero("characterCount"),
            readingTime = obj.intOrZero("readingTime"),
            viewCount = obj.intOrZero("viewCount"),
            bookmarkCount = obj.intOrZero("bookmarkCount"),
            seriesId = series?.longOrZero("seriesId")?.takeIf { it > 0 }
                ?: series?.longOrZero("id")?.takeIf { it > 0 } ?: base.seriesId,
            seriesTitle = series?.stringOrEmpty("title")?.takeIf { it.isNotBlank() } ?: base.seriesTitle,
            seriesOrder = series?.intOrZero("order")?.takeIf { it > 0 } ?: base.seriesOrder,
        )
    }

    private fun parseItem(obj: JsonObject): Novel? {
        val id = obj.stringOrEmpty("id").toLongOrNull() ?: return null
        return Novel(
            id = id,
            title = obj.stringOrEmpty("title"),
            userName = obj.stringOrEmpty("userName"),
            userId = obj.stringOrEmpty("userId").toLongOrNull() ?: 0L,
            description = cleanText(obj.stringOrEmpty("description")),
            tags = readTags(obj),
            textCount = obj.intOrZero("textCount"),
            bookmarkCount = obj.intOrZero("bookmarkCount"),
            coverUrl = obj.stringOrEmpty("url").ifEmpty { obj.stringOrEmpty("coverUrl") },
            createDate = obj.stringOrEmpty("createDate"),
            isOriginal = (obj["isOriginal"] as? JsonPrimitive)?.let { it.isString && it.content == "true" || it.content == "true" } ?: false,
            seriesId = obj.longOrZero("seriesId").takeIf { it > 0 },
            seriesTitle = obj.stringOrEmpty("seriesTitle").takeIf { it.isNotBlank() },
            seriesOrder = obj.intOrZero("seriesOrder").takeIf { it > 0 },
        )
    }

    private fun readTags(obj: JsonObject): List<String> {
        val element = obj["tags"] ?: return emptyList()
        return runCatching {
            when (element) {
                is kotlinx.serialization.json.JsonArray -> element.mapNotNull { el ->
                    when (el) {
                        is JsonPrimitive -> el.content
                        is JsonObject -> el.stringOrEmpty("tag").takeIf { it.isNotBlank() }
                        else -> null
                    }
                }

                is JsonObject -> element.arrayOrNull("tags")?.mapNotNull {
                    (it as? JsonObject)?.stringOrEmpty("tag")?.takeIf { v -> v.isNotBlank() }
                } ?: emptyList()

                else -> emptyList()
            }
        }.getOrNull() ?: emptyList()
    }

    private fun cleanText(raw: String): String =
        raw.replace(Regex("<br\\s*/?>"), "\n")
            .replace(Regex("<[^>]+>"), "")
            .trim()
}
