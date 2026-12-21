package com.nexio.pexiov.download

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.intOrZero
import com.nexio.pexiov.core.longOrZero
import com.nexio.pexiov.core.objOrNull
import com.nexio.pexiov.core.stringOrEmpty
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray

/** 页码从 0 开始。文件名和目录在入队时确定，重启、重试都不受后来更改的偏好影响（移植自上游 `DownloadPage`）。 */
data class DownloadPage(
    val id: Long,
    val index: Int,
    val title: String,
    val url: String,
    val base: String,
    val dir: String,
    val saved: Boolean = false,
    val failure: String? = null,
    val pendingUri: String? = null,
) {
    val key: String get() = if (id > 0) "${id}_p$index" else "${url}_p$index"
    val waiting: Boolean get() = !saved && failure == null
}

/** 进行中只属于当前进程。磁盘上它仍是待下载，恢复时先核对 [DownloadPage.pendingUri]。 */
data class DownloadState(val pages: List<DownloadPage> = emptyList(), val paused: Boolean = false) {
    fun enqueue(requests: List<DownloadPage>): DownloadState {
        val known = pages.mapTo(hashSetOf()) { it.key }
        val added = requests.filter { it.index >= 0 && it.url.isNotBlank() && known.add(it.key) }
        return if (added.isEmpty()) this else copy(pages = pages + added)
    }

    fun retry(key: String? = null): DownloadState = copy(
        pages = pages.map { page ->
            if (page.failure != null && (key == null || page.key == key)) page.copy(failure = null) else page
        },
    )

    fun clearCompleted(): DownloadState = copy(pages = pages.filterNot { it.saved })

    fun replace(page: DownloadPage): DownloadState = copy(pages = pages.map { if (it.key == page.key) page else it })

    fun nextWaiting(): DownloadPage? = if (paused) null else pages.firstOrNull { it.waiting }
}

/** 手写稳定字段名（version = 1），与上游 `DownloadStore` 的磁盘格式一致。 */
object DownloadStoreCodec {

    fun encode(state: DownloadState): String = buildJsonObject {
        put("version", 1)
        put("paused", state.paused)
        putJsonArray("pages") {
            state.pages.forEach { page ->
                add(
                    buildJsonObject {
                        put("id", page.id)
                        put("index", page.index)
                        put("title", page.title)
                        put("url", page.url)
                        put("base", page.base)
                        put("dir", page.dir)
                        put("saved", page.saved)
                        if (page.failure != null) put("failure", page.failure)
                        if (page.pendingUri != null) put("pending", page.pendingUri)
                    },
                )
            }
        }
    }.toString()

    fun decode(json: String?): DownloadState {
        if (json.isNullOrBlank()) return DownloadState()
        val root = PexiovJson.parseObject(json) ?: return DownloadState()
        if ((root["version"] as? JsonPrimitive)?.content?.toIntOrNull() != 1) return DownloadState()
        val pages = (root["pages"] as? JsonArray)?.mapNotNull { item ->
            val row = item as? JsonObject ?: return@mapNotNull null
            DownloadPage(
                id = row.longOrZero("id"),
                index = row.intOrZero("index"),
                title = row.stringOrEmpty("title"),
                url = row.stringOrEmpty("url"),
                base = row.stringOrEmpty("base"),
                dir = row.stringOrEmpty("dir"),
                saved = row.stringOrEmpty("saved") == "true",
                failure = row.get("failure")?.takeIf { it !is JsonNull }?.let { (it as? JsonPrimitive)?.content },
                pendingUri = row.get("pending")?.takeIf { it !is JsonNull }?.let { (it as? JsonPrimitive)?.content },
            )
        } ?: emptyList()
        return DownloadState(paused = root.stringOrEmpty("paused") == "true").enqueue(pages)
    }
}
