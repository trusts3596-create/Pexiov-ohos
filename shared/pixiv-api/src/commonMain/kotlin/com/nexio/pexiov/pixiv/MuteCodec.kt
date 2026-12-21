package com.nexio.pexiov.pixiv

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.stringOrEmpty
import com.nexio.pexiov.models.MuteEntry
import com.nexio.pexiov.models.MuteKind
import com.nexio.pexiov.models.MuteRules
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/** 屏蔽规则的持久化编解码（对应上游 `MuteRules.encode/decode`）。 */
object MuteCodec {

    fun encode(rules: MuteRules): String = buildJsonArray {
        rules.entries.forEach { entry ->
            add(
                buildJsonObject {
                    put("kind", entry.kind.code)
                    put("value", entry.value)
                    put("label", entry.label)
                },
            )
        }
    }.toString()

    fun decode(json: String?): MuteRules {
        if (json.isNullOrBlank()) return MuteRules()
        val array = PexiovJson.parseElement(json) as? JsonArray ?: return MuteRules()
        val entries = array.mapNotNull { item ->
            val obj = item as? JsonObject ?: return@mapNotNull null
            val kind = MuteKind.fromCode(obj.stringOrEmpty("kind")) ?: return@mapNotNull null
            MuteEntry.create(kind, obj.stringOrEmpty("value"), obj.stringOrEmpty("label"))
        }.distinctBy { it.key }
        return MuteRules(entries)
    }

    /** 兼容：单个 JsonPrimitive 文本。 */
    fun primitiveText(value: JsonPrimitive?): String = value?.content.orEmpty()
}
