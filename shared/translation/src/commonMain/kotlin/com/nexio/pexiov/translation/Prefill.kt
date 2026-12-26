package com.nexio.pexiov.translation

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.arrayOrNull
import com.nexio.pexiov.core.objOrNull
import com.nexio.pexiov.core.stringOrEmpty
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/**
 * 本地化填充（i18n / prefill）底层校验器（与 HarmonyOS ArkTS 侧 `common/Prefill.ets` 语义一致）。
 *
 * 规则（与 ArkTS 侧同口径，改一处须同步另一处）：
 *  1. key 必须在白名单内；2. value 非空、无换行/制表控制字符、长度 ≤ [MAX_VALUE_LEN]；
 *  3. 占位符（%s/%d/%f，%% 忽略）序列与基准（zh 词条）完全一致；4. 语言必须匹配；
 *  5. 只填补缺失/未锁定字段，已有用户编辑不覆盖；6. 校验失败回退既有值/基准值，绝不裸露原始 key。
 */
object PrefillGuard {
    const val MAX_VALUE_LEN: Int = 200

    /** 占位符序列：%s/%d/%f 按出现顺序提取（%% 忽略）。 */
    fun placeholders(text: String): String {
        val out = StringBuilder()
        var i = 0
        while (i < text.length) {
            val ch = text[i]
            if (ch == '%' && i + 1 < text.length) {
                val next = text[i + 1]
                if (next == '%') { i += 2; continue }
                if (next == 's' || next == 'd' || next == 'f') { out.append(next); i += 2; continue }
            }
            i += 1
        }
        return out.toString()
    }

    /** 校验单条候选：返回空串表示通过，否则返回拒绝原因。 */
    fun validate(key: String, lang: String, value: String, baseValue: String, allowedKeys: List<String>, candidateLang: String): String {
        if (key.isEmpty()) return "empty-key"
        if (allowedKeys.indexOf(key) < 0) return "key-not-allowed"
        if (candidateLang != lang) return "lang-mismatch"
        if (value.isEmpty() || value.trim().isEmpty()) return "empty-value"
        if (value.length > MAX_VALUE_LEN) return "value-too-long"
        if (value.indexOf('\n') >= 0 || value.indexOf('\r') >= 0 || value.indexOf('\t') >= 0) return "control-char"
        if (value == key) return "raw-key-value"
        if (baseValue.isNotEmpty() && placeholders(baseValue) != placeholders(value)) return "placeholder-mismatch"
        return ""
    }
}

/** 预填合并入口（底层版）：过滤 → 校验 → 按优先级合并（仅填补缺失/未锁定）→ 失败回退既有值。 */
object Prefill {
    const val SCENE_SEARCH: String = "search"

    /**
     * @param scene 场景（如 "search"）
     * @param candidatesJson `[{key,lang,value,priority}]`
     * @param existingJson 现有值 `{key:value}`
     * @param lockedJson 已锁定 key 数组
     * @param allowedKeysJson 白名单 key 数组
     * @param baseValuesJson 基准（zh）值 `{key:value}`
     * @param lang 当前语言（zh / en）
     * @return `{values:{}, applied:[], skipped:[]}`
     */
    fun apply(
        scene: String,
        candidatesJson: String,
        existingJson: String,
        lockedJson: String,
        allowedKeysJson: String,
        baseValuesJson: String,
        lang: String,
    ): String {
        val existing = PexiovJson.parseObject(existingJson) ?: JsonObject(emptyMap())
        val baseValues = PexiovJson.parseObject(baseValuesJson) ?: JsonObject(emptyMap())
        val locked = stringList(lockedJson)
        val allowedKeys = stringList(allowedKeysJson)
        val candidates = parseCandidates(candidatesJson)

        val values = linkedMapOf<String, String>()
        existing.forEach { (k, v) -> values[k] = (v as? JsonPrimitive)?.content ?: "" }
        val applied = ArrayList<String>()
        val skipped = ArrayList<String>()
        val seen = ArrayList<String>()

        // 优先级高的先到（稳定排序，保持同优先级闯入顺序）。
        val sorted = candidates.sortedByDescending { it.priority }
        for (item in sorted) {
            val baseValue = (baseValues[item.key] as? JsonPrimitive)?.content ?: ""
            val reason = PrefillGuard.validate(item.key, lang, item.value, baseValue, allowedKeys, item.lang)
            if (reason.isNotEmpty()) { skipped.add(item.key); continue }
            if (locked.indexOf(item.key) >= 0) { skipped.add(item.key); continue }
            if (seen.indexOf(item.key) >= 0) continue
            val cur = values[item.key]
            if (cur != null && cur.isNotEmpty()) { skipped.add(item.key); continue }
            values[item.key] = item.value
            seen.add(item.key)
            applied.add(item.key)
        }
        // 补齐缺失 key 的既有回退（绝不裸露 key）。
        for (k in allowedKeys) {
            if (!values.containsKey(k)) values[k] = (baseValues[k] as? JsonPrimitive)?.content ?: ""
        }
        return buildJsonObject {
            put("scene", scene)
            put("values", buildJsonObject { values.forEach { (k, v) -> put(k, v) } })
            put("applied", buildJsonArray { applied.forEach { add(JsonPrimitive(it)) } })
            put("skipped", buildJsonArray { skipped.forEach { add(JsonPrimitive(it)) } })
        }.toString()
    }

    private data class Candidate(val key: String, val lang: String, val value: String, val priority: Int)

    private fun parseCandidates(json: String): List<Candidate> {
        val arr = PexiovJson.parseElement(json) as? JsonArray ?: return emptyList()
        return arr.mapNotNull { el ->
            val o = el as? JsonObject ?: return@mapNotNull null
            Candidate(
                key = o.stringOrEmpty("key"),
                lang = o.stringOrEmpty("lang"),
                value = o.stringOrEmpty("value"),
                priority = o["priority"]?.let { (it as? JsonPrimitive)?.content?.toIntOrNull() } ?: 0,
            )
        }
    }

    private fun stringList(json: String): List<String> {
        val arr = PexiovJson.parseElement(json) as? JsonArray ?: return emptyList()
        return arr.mapNotNull { (it as? JsonPrimitive)?.content }
    }
}

/** 翻译批处理底层预留接口（规划阶段，不发起网络请求）。 */
object TranslationBatch {
    const val MAX_BATCH_ITEMS: Int = 24

    /**
     * 规划一批待译文本：去重、截断空白、超长跳过（返回 skipped），保持原始顺序。
     * 返回 `{items:[{index,text}], skipped:[{index,reason}], count}`。
     */
    fun plan(textsJson: String): String {
        val arr = PexiovJson.parseElement(textsJson) as? JsonArray ?: JsonArray(emptyList())
        val items = ArrayList<Pair<Int, String>>()
        val skipped = ArrayList<Pair<Int, String>>()
        val seen = HashSet<String>()
        var i = 0
        for (el in arr) {
            val raw = (el as? JsonPrimitive)?.content ?: ""
            val text = raw.trim()
            when {
                text.isEmpty() -> skipped.add(i to "empty")
                text.length > TranslationRules.MAX_CHARS -> skipped.add(i to "too-long")
                !seen.add(text) -> skipped.add(i to "duplicate")
                items.size >= MAX_BATCH_ITEMS -> skipped.add(i to "batch-full")
                else -> items.add(i to text)
            }
            i += 1
        }
        return buildJsonObject {
            put("count", items.size)
            put("items", buildJsonArray { items.forEach { (idx, t) -> add(buildJsonObject { put("index", idx); put("text", t) }) } })
            put("skipped", buildJsonArray { skipped.forEach { (idx, r) -> add(buildJsonObject { put("index", idx); put("reason", r) }) } })
        }.toString()
    }
}