package com.apauruseya7866er.inkbound

import okhttp3.Headers
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NovelHttpTest {

    private val mobileUa =
        "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 " +
            "(KHTML, like Gecko) Chrome/125.0.0.0 Mobile Safari/537.36"

    @Test
    fun `fills deviceUserAgent when request omits User-Agent`() {
        val req = NovelHttp.buildNovelRequest(
            url = "https://www.novelupdates.com/",
            method = "GET",
            headers = mapOf("Accept" to "*/*"),
            body = null,
            deviceUserAgent = mobileUa,
        )

        assertEquals(mobileUa, req.header("User-Agent"))
    }

    @Test
    fun `preserves explicit Windows desktop User-Agent for plugins like Webnovel`() {
        val webnovelDesktopUa =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 " +
                "(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

        val req = NovelHttp.buildNovelRequest(
            url = "https://www.webnovel.com/stories/novel?orderBy=1&pageIndex=1",
            method = "GET",
            headers = mapOf("User-Agent" to webnovelDesktopUa),
            body = null,
            deviceUserAgent = mobileUa,
        )

        assertEquals(webnovelDesktopUa, req.header("User-Agent"))
    }

    @Test
    fun `preserves lowercase user-agent header without overwriting`() {
        val customUa = "CustomDesktop/2.0 (Windows NT 10.0)"

        val req = NovelHttp.buildNovelRequest(
            url = "https://www.webnovel.com/",
            method = "GET",
            headers = mapOf("user-agent" to customUa),
            body = null,
            deviceUserAgent = mobileUa,
        )

        assertEquals(customUa, req.header("User-Agent"))
    }

    @Test
    fun `detects Cloudflare geo-blocks and avoids marking them as solvable challenges`() {
        val headers = Headers.headersOf("Server", "cloudflare")
        val error1009Body =
            "<html><body><h1>Error 1009</h1><p>The owner of this website has banned the country or region your IP address is in.</p></body></html>"

        assertTrue(NovelHttp.isCloudflareGeoBlock(403, headers, error1009Body))
        assertFalse(NovelHttp.looksLikeChallenge(403, headers, error1009Body))
        assertTrue(NovelHttp.isCloudflareGeoBlock(451, Headers.headersOf(), "Unavailable For Legal Reasons"))
    }

    @Test
    fun `detects cf-mitigated challenge header even without full body`() {
        val headers = Headers.headersOf(
            "Server", "cloudflare",
            "cf-mitigated", "challenge",
        )
        assertTrue(NovelHttp.looksLikeChallenge(403, headers, ""))
        assertFalse(NovelHttp.isCloudflareGeoBlock(403, headers, ""))
    }
}
