package com.apauruseya7866er.inkbound

import com.apauruseya7866er.inkbound.cloudstream.Doh
import com.apauruseya7866er.inkbound.cloudstream.WebkitCookieJar
import com.lagradost.cloudstream3.CloudStreamApp
import eu.kanade.tachiyomi.network.AndroidCookieJar
import eu.kanade.tachiyomi.network.FlareSolverrConfig
import eu.kanade.tachiyomi.network.NetworkHelper
import eu.kanade.tachiyomi.network.interceptor.CloudflareInterceptor
import eu.kanade.tachiyomi.network.interceptor.CloudflareRequiredException
import eu.kanade.tachiyomi.network.interceptor.FlareSolverrClient
import java.io.IOException
import java.net.MalformedURLException
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody

/**
 * Dedicated OkHttp fetch used ONLY for the LNReader novel-plugin path.
 * The reason this exists at all: a plain OkHttpClient on Android rides the
 * platform TLS stack (Conscrypt/BoringSSL), which produces a Chrome-like
 * JA3/TLS fingerprint — the same one the real LNReader app (React Native ->
 * OkHttp) presents. dart:io/Dio's fingerprint is what gets 403'd by
 * Cloudflare's bot-fight on sources like webnovel.com, no header block fixes
 * that. So do NOT install a custom SSLSocketFactory/TrustManager here — a
 * bespoke one would throw away the exact stack this file exists to use.
 */
object NovelHttp {
    /**
     * The device's real WebView User-Agent, set once from MainActivity.
     *
     * Dart sends a fixed desktop-Chrome string, and Cloudflare cross-checks the
     * UA against the TLS fingerprint and client hints — a Windows Chrome UA
     * arriving on an Android BoringSSL handshake is an obvious mismatch, and
     * novelupdates.com answers it with `cf-mitigated: challenge`. The real
     * LNReader app sends the device's own UA (its persisted getUserAgent), so
     * its UA and its TLS agree. NetworkHelper already does exactly this for the
     * Mihon lane, for the same reason.
     *
     * Null until set (tests, or before MainActivity runs) — the caller's own
     * header is used then, which is the behaviour that existed before.
     */
    @Volatile
    var deviceUserAgent: String? = null

    /**
     * Application context, set once from MainActivity.
     *
     * The Cloudflare interceptor needs a Context to build its solver WebView and
     * its main-thread executor. It deliberately does NOT read
     * [CloudStreamApp.getContext]: that is populated by the CloudStream
     * PluginHost, which a novel-only build never stands up — so asking it here
     * returned null on precisely the build whose only lane is this one, and the
     * interceptor was skipped silently.
     */
    @Volatile
    var appContext: android.content.Context? = null

    @Volatile
    private var explicitDnsChoice: Int? = null

    private val clientLock = Any()
    private var primaryClient: OkHttpClient? = null
    private var dpiFallbackClient: OkHttpClient? = null
    private var builtDnsChoice: Int = Int.MIN_VALUE

    /** Updates the in-app DoH provider and drops cached clients so the next
     *  request rebuilds immediately with the new DNS choice. */
    fun setDns(choice: Int) {
        synchronized(clientLock) {
            explicitDnsChoice = choice
            primaryClient = null
            dpiFallbackClient = null
        }
    }

    private fun currentDnsChoice(context: android.content.Context?): Int =
        explicitDnsChoice ?: context?.let { Doh.choice(it) } ?: Doh.OFF

    private fun buildClient(
        context: android.content.Context?,
        dnsChoice: Int,
        fallbackDpi: Boolean,
    ): OkHttpClient {
        val builder = OkHttpClient.Builder()
            .followRedirects(true)
            .followSslRedirects(true)
            .cookieJar(WebkitCookieJar())
            // Keep connectTimeout bounded to 10s so a blackholed ISP SNI/IP
            // drop leaves enough budget inside LnReaderRuntime's 30s call cap
            // for the DoH + TLS ClientHello fragmentation fallback to succeed.
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(25, TimeUnit.SECONDS)
            .callTimeout(28, TimeUnit.SECONDS)

        val effectiveDns = if (fallbackDpi && dnsChoice == Doh.OFF) {
            Doh.CLOUDFLARE
        } else {
            dnsChoice
        }
        Doh.apply(builder, effectiveDns, autoFallback = true)

        if (fallbackDpi) {
            builder.socketFactory(DpiBypassSocketFactory())
        }

        if (context != null) {
            FlareSolverrConfig.load(context)
            builder.addInterceptor(
                CloudflareInterceptor(
                    context,
                    AndroidCookieJar(),
                    { NetworkHelper.defaultUserAgentProvider() },
                    FlareSolverrClient.shared(),
                )
            )
        }
        return builder.build()
    }

    private fun getClient(fallbackDpi: Boolean): OkHttpClient {
        val context = appContext ?: CloudStreamApp.getContext()
        val choice = currentDnsChoice(context)
        synchronized(clientLock) {
            if (choice != builtDnsChoice) {
                primaryClient = null
                dpiFallbackClient = null
                builtDnsChoice = choice
            }
            if (fallbackDpi) {
                return dpiFallbackClient ?: buildClient(context, choice, fallbackDpi = true)
                    .also { dpiFallbackClient = it }
            }
            return primaryClient ?: buildClient(context, choice, fallbackDpi = false)
                .also { primaryClient = it }
        }
    }

    /** What a novel fetch answers with. Response headers are carried because
     *  some plugins read a page count / content-type / token off them and
     *  throw without it. */
    data class Response(
        val status: Int,
        val body: String,
        val url: String,
        val headers: Map<String, String>,
        /** Cloudflare wants a human to pass a challenge. Dart surfaces this as
         *  the "Solve Cloudflare" prompt — without it a fresh install can never
         *  mint the cf_clearance that the shared WebView jar then carries, and
         *  the source stays blocked forever. */
        val cloudflare: Boolean,
        /** The host returned a regional/IP block (HTTP 451 or Cloudflare
         *  Error 1009/1020) that a WebView challenge solve cannot clear. */
        val geoBlocked: Boolean = false,
    )

    internal fun isCloudflareGeoBlock(
        status: Int,
        headers: okhttp3.Headers,
        body: String,
    ): Boolean {
        if (status == 451) return true
        if (status != 403) return false
        val lower = body.lowercase()
        val server = headers["server"]?.lowercase().orEmpty()
        if (!server.contains("cloudflare") && !lower.contains("cloudflare")) return false
        return lower.contains("error 1009") ||
            lower.contains("error 1020") ||
            lower.contains("banned the country or region") ||
            lower.contains("sorry, you have been blocked") ||
            lower.contains("you are unable to access") ||
            (lower.contains("access denied") && lower.contains("cf-error-code"))
    }

    /** `cf-mitigated: challenge` is Cloudflare saying so outright; 403/503 from
     *  a cloudflare server is the older signal — except when the body is a
     *  permanent country/IP ban (Error 1009/1020), which no challenge solve can
     *  clear. */
    internal fun looksLikeChallenge(
        status: Int,
        headers: okhttp3.Headers,
        body: String = "",
    ): Boolean {
        if (isCloudflareGeoBlock(status, headers, body)) return false
        if (headers["cf-mitigated"]?.lowercase() == "challenge") return true
        val server = headers["server"]?.lowercase().orEmpty()
        if (!server.contains("cloudflare")) return false
        return status == 403 || status == 503
    }


    /** Builds the OkHttp [Request], filling in [deviceUserAgent] only when the
     *  caller did not supply a non-blank `User-Agent` header. Plugins like
     *  WebNovel explicitly send a desktop Windows UA so `www.webnovel.com`
     *  does not redirect to `m.webnovel.com/category`; Dart omits the generic
     *  fallback UA on Android so explicit plugin UAs are never clobbered. */
    internal fun buildNovelRequest(
        url: String,
        method: String,
        headers: Map<String, String>,
        body: String?,
        deviceUserAgent: String? = this.deviceUserAgent,
    ): Request {
        val verb = method.uppercase()
        val reqBody = when {
            body != null -> body.toRequestBody(null)
            // POST/PUT/PATCH require a body per OkHttp; GET/HEAD/DELETE must not.
            verb == "POST" || verb == "PUT" || verb == "PATCH" -> "".toRequestBody(null)
            else -> null
        }
        val requestBuilder = Request.Builder().url(url).method(verb, reqBody)
        headers.forEach { (k, v) -> requestBuilder.header(k, v) }
        deviceUserAgent?.let { ua ->
            val sent = headers.entries
                .firstOrNull { it.key.equals("User-Agent", ignoreCase = true) }?.value
            if (sent.isNullOrBlank()) {
                requestBuilder.header("User-Agent", ua)
            }
        }
        return requestBuilder.build()
    }

    private fun executeCall(client: OkHttpClient, builtRequest: Request): Response {
        client.newCall(builtRequest).execute().use { response ->
            val respBody = response.body?.string() ?: ""
            // A header can legitimately repeat (Set-Cookie); join the way HTTP
            // itself does so nothing is silently dropped.
            val respHeaders = response.headers.names().associateWith { name ->
                response.headers.values(name).joinToString(", ")
            }
            val geo = isCloudflareGeoBlock(response.code, response.headers, respBody)
            val cf = !geo && looksLikeChallenge(response.code, response.headers, respBody)
            return Response(
                status = response.code,
                body = respBody,
                url = response.request.url.toString(),
                headers = respHeaders,
                cloudflare = cf,
                geoBlocked = geo,
            )
        }
    }

    /** Runs the call off the calling thread. */
    suspend fun request(
        url: String,
        method: String,
        headers: Map<String, String>,
        body: String?,
        forceDpiBypass: Boolean = false,
    ): Response = withContext(Dispatchers.IO) {
        val builtRequest = buildNovelRequest(url, method, headers, body)
        if (forceDpiBypass) {
            return@withContext try {
                executeCall(getClient(fallbackDpi = true), builtRequest)
            } catch (cf: CloudflareRequiredException) {
                Response(403, "", cf.url, emptyMap(), cloudflare = true, geoBlocked = false)
            }
        }

        try {
            executeCall(getClient(fallbackDpi = false), builtRequest)
        } catch (e: CloudflareRequiredException) {
            // The interceptor's headless WebView could not clear an interactive
            // challenge. Reported as a 403 with cloudflare=true rather than a
            // thrown error so the plugin sees an ordinary refused fetch (it is
            // JavaScript and swallows its own failures anyway) and Dart latches
            // NovelCloudflare, which is what makes the visible
            // SourceWebViewActivity solve get offered.
            Response(403, "", e.url, emptyMap(), cloudflare = true, geoBlocked = false)
        } catch (e: MalformedURLException) {
            throw e
        } catch (_: IOException) {
            // Retry once via Cloudflare DoH + TLS ClientHello fragmentation when
            // ISP DNS poisoning or SNI DPI dropped/timed out the primary path.
            try {
                executeCall(getClient(fallbackDpi = true), builtRequest)
            } catch (cf: CloudflareRequiredException) {
                Response(403, "", cf.url, emptyMap(), cloudflare = true, geoBlocked = false)
            }
        }
    }
}
