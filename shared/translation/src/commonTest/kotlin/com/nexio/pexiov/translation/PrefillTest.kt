package com.nexio.pexiov.translation

import com.nexio.pexiov.core.PexiovJson
import com.nexio.pexiov.core.arrayOrNull
import com.nexio.pexiov.core.objOrNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class PrefillTest {

    @Test
    fun placeholdersExtractsInOrderAndIgnoresDoublePercent() {
        assertEquals("sd", PrefillGuard.placeholders("A %s of %d items (100%%)"))
        assertEquals("", PrefillGuard.placeholders("loop on %%s literal"))
        assertEquals("sfd", PrefillGuard.placeholders("%s%f%d"))
    }

    @Test
    fun validateRejectsBadCandidates() {
        val allowed = listOf("k1", "k2")
        assertEquals("key-not-allowed", PrefillGuard.validate("x", "en", "v", "", allowed, "en"))
        assertEquals("lang-mismatch", PrefillGuard.validate("k1", "en", "v", "", allowed, "zh"))
        assertEquals("empty-value", PrefillGuard.validate("k1", "en", "   ", "", allowed, "en"))
        assertEquals("control-char", PrefillGuard.validate("k1", "en", "a\nb", "", allowed, "en"))
        assertEquals("raw-key-value", PrefillGuard.validate("k1", "en", "k1", "", allowed, "en"))
        assertEquals("placeholder-mismatch", PrefillGuard.validate("k1", "en", "no slot", "共 %d 条", allowed, "en"))
        assertEquals("value-too-long", PrefillGuard.validate("k1", "en", "a".repeat(PrefillGuard.MAX_VALUE_LEN + 1), "", allowed, "en"))
        assertEquals("", PrefillGuard.validate("k1", "en", "ok %d", "共 %d 条", allowed, "en"))
    }

    @Test
    fun applyFillsMissingOnlyAndHonorsPriorityLockAndFallback() {
        val candidates = """
            [
              {"key":"k1","lang":"en","value":"low","priority":1},
              {"key":"k1","lang":"en","value":"high","priority":5},
              {"key":"k2","lang":"en","value":"locked","priority":9},
              {"key":"k3","lang":"en","value":"existing","priority":9},
              {"key":"k3","lang":"zh","value":"wrong-lang","priority":9},
              {"key":"bad","lang":"en","value":"not allowed","priority":9}
            ]
        """.trimIndent()
        val existing = """{"k3":"mine"}"""
        val out = Prefill.apply(
            scene = Prefill.SCENE_SEARCH,
            candidatesJson = candidates,
            existingJson = existing,
            lockedJson = """["k2"]""",
            allowedKeysJson = """["k1","k2","k3","k4"]""",
            baseValuesJson = """{"k1":"中文","k2":"中文2","k3":"中文3","k4":"中文4"}""",
            lang = "en",
        )
        val root = PexiovJson.parseObject(out)
        assertNotNull(root)
        val values = root.objOrNull("values")
        assertNotNull(values)
        assertEquals("high", (values["k1"] as? JsonPrimitive)?.content)
        assertEquals("mine", (values["k3"] as? JsonPrimitive)?.content)
        // k2 locked -> skipped, falls back to base value; k4 missing -> base fallback (never raw key)
        assertEquals("中文2", (values["k2"] as? JsonPrimitive)?.content)
        assertEquals("中文4", (values["k4"] as? JsonPrimitive)?.content)
        val applied = root.arrayOrNull("applied")?.mapNotNull { (it as? JsonPrimitive)?.content }
        assertEquals(listOf("k1"), applied)
        assertTrue(root.arrayOrNull("skipped")?.isNotEmpty() == true)
    }

    @Test
    fun translationBatchPlanDedupesTrimsAndSkips() {
        val plan = TranslationBatch.plan("""["  hello  ","hello","","world"]""")
        val root = PexiovJson.parseObject(plan)
        assertNotNull(root)
        assertEquals(2, (root["count"] as? JsonPrimitive)?.content?.toInt())
        val items = root.arrayOrNull("items")
        assertNotNull(items)
        assertEquals(2, items.size)
        assertEquals("hello", (items[0] as kotlinx.serialization.json.JsonObject)["text"]?.let { (it as? JsonPrimitive)?.content })
    }
}