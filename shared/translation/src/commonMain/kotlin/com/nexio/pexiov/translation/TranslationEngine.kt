package com.nexio.pexiov.translation

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.objOrNull
import com.nexio.pexiov.core.stringOrEmpty
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray

/**
 * 一次请求的不可变连接配置（移植自上游 `TranslationEngine`）。不要把密钥放进日志或缓存名。
 * 上游使用 OkHttp HttpUrl；这里在 commonMain 里做等价的 URL 规范化。
 */
data class TranslationEngine(
    val endpoint: String,
    val key: String,
    val model: String,
    val noThinking: Boolean,
    val ollama: Boolean,
) {
    private val parsed: ParsedUrl? = ParsedUrl.parse(endpoint.trim())?.takeIf {
        it.username.isEmpty() && it.password.isEmpty() && it.fragment.isEmpty()
    }
    private val base: String = parsed?.path.orEmpty().trimEnd('/')
    private val prefix: String = if (ollama) {
        base.removeSuffix("/api/chat").removeSuffix("/api/tags").removeSuffix("/api").removeSuffix("/v1") + "/api"
    } else {
        when {
            base.endsWith("/chat/completions") -> base.removeSuffix("/chat/completions")
            base.endsWith("/v1") -> base
            else -> "$base/v1"
        }
    }

    private fun path(suffix: String): String {
        val p = parsed ?: return ""
        return "${p.scheme}://${p.authority}${prefix}$suffix"
    }

    val chatUrl: String = path(if (ollama) "/chat" else "/chat/completions")
    val modelsUrl: String = path(if (ollama) "/tags" else "/models")
    val deepSeek: Boolean = !ollama && parsed?.host == "api.deepseek.com"
    val ready: Boolean
        get() = chatUrl.isNotEmpty() && model.isNotBlank() && (ollama || key.isNotBlank()) && key.all { it.code in 32..126 }

    fun headers(listModels: Boolean): Map<String, String> {
        val headers = linkedMapOf("Content-Type" to "application/json")
        if (key.isNotBlank()) headers["Authorization"] = "Bearer $key"
        return headers
    }

    fun url(listModels: Boolean): String = if (listModels) modelsUrl else chatUrl

    /** 翻译请求体（OpenAI 兼容 / Ollama chat）。 */
    fun requestBody(systemPrompt: String, userText: String): String = buildJsonObject {
        put("model", model)
        put("stream", false)
        if (ollama && noThinking) put("think", false)
        putJsonArray("messages") {
            if (systemPrompt.isNotBlank()) {
                add(buildJsonObject { put("role", "system"); put("content", systemPrompt) })
            }
            add(buildJsonObject { put("role", "user"); put("content", userText) })
        }
    }.toString()
}

private data class ParsedUrl(val scheme: String, val authority: String, val path: String, val fragment: String) {
    val host: String get() = authority.substringAfter('@').substringBefore(':').lowercase()
    val username: String get() = authority.substringBefore('@').substringBefore(':').takeIf { authority.contains('@') }.orEmpty()
    val password: String get() = authority.substringBefore('@').substringAfter(':', "").takeIf { authority.contains('@') }.orEmpty()

    companion object {
        private val pattern = Regex("^([a-zA-Z][a-zA-Z0-9+.-]*)://([^/?#]*)([^?#]*)(?:\\?[^#]*)?(?:#(.*))?$")
        fun parse(raw: String): ParsedUrl? {
            val m = pattern.matchEntire(raw) ?: return null
            val scheme = m.groupValues[1].lowercase()
            if (scheme != "http" && scheme != "https") return null
            return ParsedUrl(scheme, m.groupValues[2], m.groupValues[3], m.groupValues[4])
        }
    }
}

enum class TranslationIssue(val label: String) {
    FILTERED("内容过滤"),
    REFUSED("服务拒译"),
    TRUNCATED("响应截断"),
    FORMAT("译文格式异常"),
    NETWORK("网络中断"),
    AUTH("认证失败"),
    RATE_LIMIT("请求限流"),
    SERVICE("服务异常"),
}

class TranslationFailure(val issue: TranslationIssue, message: String = issue.label) : Exception(message)

/** 翻译响应分类（移植自上游 `TranslationResponse`）。 */
object TranslationResponse {
    private fun refusal(reason: String?): TranslationIssue? = when (reason?.lowercase()) {
        "content_filter", "content_policy_violation", "content_filtered", "content_blocked", "sensitive_content" ->
            TranslationIssue.FILTERED
        "refusal", "refused" -> TranslationIssue.REFUSED
        else -> null
    }

    private fun errorType(root: JsonObject): TranslationIssue? {
        val error = root["error"] ?: return null
        if (error !is JsonObject) return refusal((error as? JsonPrimitive)?.content)
        return refusal(error.stringOrEmpty("code")) ?: refusal(error.stringOrEmpty("type")) ?: refusal(error.stringOrEmpty("reason"))
    }

    fun httpError(code: Int, body: String): TranslationFailure {
        val flagged = if (code == 400 && body.contains("Content Exists Risk", ignoreCase = true)) {
            TranslationIssue.FILTERED
        } else {
            PexiovJson.parseObject(body)?.let { errorType(it) }
        }
        val issue = flagged ?: when (code) {
            401, 403 -> TranslationIssue.AUTH
            429 -> TranslationIssue.RATE_LIMIT
            408, 504 -> TranslationIssue.NETWORK
            else -> TranslationIssue.SERVICE
        }
        return TranslationFailure(issue, "${issue.label} · HTTP $code")
    }

    private val refusalLine = Regex(
        """^(?:(?:抱歉|对不起|很抱歉)[，,。 ]*)?我(?:无法|不能)(?:为你|为您)?(?:翻译|提供翻译)(?:这段|该|此)(?:内容|文本|文字|请求)[。！! ]*$""" +
            """|^(?:sorry[, ]+)?i (?:cannot|can't|am unable to) translate (?:this|that) (?:text|content|passage)[.! ]*$""",
        RegexOption.IGNORE_CASE,
    )

    fun content(body: String, ollama: Boolean): String {
        val root = PexiovJson.parseObject(body) ?: throw TranslationFailure(TranslationIssue.FORMAT, "响应不是 JSON")
        errorType(root)?.let { throw TranslationFailure(it) }
        val error = root["error"]
        if (error != null && !(error is kotlinx.serialization.json.JsonNull)) {
            val message = if (error is JsonObject) error.stringOrEmpty("message") else (error as? JsonPrimitive)?.content
            val issue = if (message.equals("invalid api key", ignoreCase = true)) TranslationIssue.AUTH else TranslationIssue.SERVICE
            throw TranslationFailure(issue, if (issue == TranslationIssue.AUTH) "invalid api key" else issue.label)
        }
        val choice = if (ollama) {
            root
        } else {
            (root["choices"] as? JsonArray)?.firstOrNull() as? JsonObject
                ?: throw TranslationFailure(TranslationIssue.FORMAT)
        }
        val reason = (choice[(if (ollama) "done_reason" else "finish_reason")] as? JsonPrimitive)?.takeIf { it.isString }?.content
        refusal(reason)?.let { throw TranslationFailure(it) }
        if (reason == "length" || reason == "max_tokens") throw TranslationFailure(TranslationIssue.TRUNCATED)
        if (reason in listOf("aborted", "insufficient_system_resource")) throw TranslationFailure(TranslationIssue.SERVICE)
        if (ollama && (root["done"] as? JsonPrimitive)?.content == "false") {
            throw TranslationFailure(TranslationIssue.TRUNCATED)
        }
        val message = choice.objOrNull("message") ?: throw TranslationFailure(TranslationIssue.FORMAT)
        if (!message.stringOrEmpty("refusal").isNullOrBlank()) throw TranslationFailure(TranslationIssue.REFUSED)
        val value = message.stringOrEmpty("content").trim()
        if (value.isBlank()) throw TranslationFailure(TranslationIssue.FORMAT)
        if (refusalLine.matches(value)) throw TranslationFailure(TranslationIssue.REFUSED)
        return value
    }
}

/** 翻译规则文本规范化（移植自上游 `TranslationRules`）。 */
object TranslationRules {
    const val MAX_CHARS: Int = 8000

    fun normalize(text: String): String = text.replace("\r\n", "\n").trim().take(MAX_CHARS)

    fun prompt(targetLang: String, rules: String): String = buildString {
        append("You are a translation engine. Translate the user's text into $targetLang. ")
        append("Keep the original line breaks and paragraph structure. Output only the translation.")
        if (rules.isNotBlank()) {
            append("\n\nAdditional rules:\n")
            append(rules)
        }
    }

    @Suppress("unused")
    private fun unused(): JsonArray = buildJsonArray { }
}
