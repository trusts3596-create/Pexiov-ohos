package com.nexio.pexiov.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class CoreInfoTest {
    @Test
    fun upstreamVersionMatchesAudit() {
        assertEquals("1.6.119", CoreInfo.UPSTREAM_VERSION_NAME)
        assertTrue(CoreInfo.SHARED_VERSION.isNotBlank())
    }
}
