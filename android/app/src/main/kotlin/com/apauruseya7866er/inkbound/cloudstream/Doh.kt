package com.apauruseya7866er.inkbound.cloudstream

import android.content.Context
import okhttp3.Dns
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.dnsoverhttps.DnsOverHttps
import java.net.Inet4Address
import java.net.InetAddress
import java.net.UnknownHostException
import java.util.concurrent.TimeUnit

/**
 * DNS-over-HTTPS provider & ISP-hijack fallback shared by CloudStream and
 * [com.apauruseya7866er.inkbound.NovelHttp].
 *
 * Uses hard-coded bootstrap IPs so the DoH endpoint resolves even when the ISP
 * blocks or poisons plain DNS. A dedicated interceptor-free bootstrap client
 * runs the DoH queries so they never pass through WebView cookie jars or
 * Cloudflare interceptors.
 */
object Doh {
    const val OFF = 0
    const val CLOUDFLARE = 1
    const val GOOGLE = 2
    const val ADGUARD = 3
    const val QUAD9 = 4

    private const val PREFS_NAME = "zangetsu_cs"
    private const val KEY_DNS_CHOICE = "dns_choice"

    private val bootstrapClient: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(10, TimeUnit.SECONDS)
            .callTimeout(12, TimeUnit.SECONDS)
            .build()
    }

    fun choice(context: Context): Int =
        runCatching {
            context.applicationContext
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getInt(KEY_DNS_CHOICE, OFF)
        }.getOrDefault(OFF)

    fun saveChoice(context: Context, choice: Int) {
        runCatching {
            context.applicationContext
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putInt(KEY_DNS_CHOICE, choice)
                .apply()
        }
    }

    private fun ips(vararg s: String): List<InetAddress> =
        s.mapNotNull { runCatching { InetAddress.getByName(it) }.getOrNull() }

    /** True when [addr] is a loopback, unspecified (`0.0.0.0`), link-local, or
     *  private RFC1918 address — a common signature of ISP DNS poisoning on
     *  Indian and Asian broadband/mobile networks. */
    internal fun isHijackedAddress(addr: InetAddress): Boolean =
        addr.isAnyLocalAddress ||
            addr.isLoopbackAddress ||
            addr.isLinkLocalAddress ||
            addr.isSiteLocalAddress

    /** Orders IPv4 addresses ahead of IPv6 so networks with broken or
     *  blackholed IPv6 routes don't burn a full connect timeout before trying
     *  IPv4, while preserving IPv6 as fallback on IPv6-only networks. */
    internal fun preferIpv4First(addrs: List<InetAddress>): List<InetAddress> {
        if (addrs.size <= 1) return addrs
        val (v4, other) = addrs.partition { it is Inet4Address }
        return if (v4.isEmpty() || other.isEmpty()) addrs else v4 + other
    }

    internal fun buildDohDns(choice: Int): Dns? {
        val url: String
        val bootstrap: List<InetAddress>
        when (choice) {
            CLOUDFLARE -> {
                url = "https://cloudflare-dns.com/dns-query"
                bootstrap = ips(
                    "1.1.1.1", "1.0.0.1",
                    "162.159.36.1", "162.159.46.1",
                    "2606:4700:4700::1111", "2606:4700:4700::1001",
                )
            }
            GOOGLE -> {
                url = "https://dns.google/dns-query"
                bootstrap = ips(
                    "8.8.8.8", "8.8.4.4",
                    "2001:4860:4860::8888", "2001:4860:4860::8844",
                )
            }
            ADGUARD -> {
                url = "https://dns.adguard-dns.com/dns-query"
                bootstrap = ips("94.140.14.14", "94.140.15.15")
            }
            QUAD9 -> {
                url = "https://dns.quad9.net/dns-query"
                bootstrap = ips(
                    "9.9.9.9", "149.112.112.112",
                    "2620:fe::fe", "2620:fe::9",
                )
            }
            else -> return null
        }
        return runCatching {
            DnsOverHttps.Builder()
                .client(bootstrapClient)
                .url(url.toHttpUrl())
                .bootstrapDnsHosts(bootstrap)
                .build()
        }.getOrNull()
    }

    /** Wraps [systemDns] with DoH for [choice], or (when [choice] is [OFF] and
     *  [autoFallback] is true) falls back to [fallbackChoice] whenever system
     *  DNS fails or returns only hijacked/private addresses. */
    internal fun createSmartDns(
        choice: Int,
        autoFallback: Boolean = true,
        systemDns: Dns = Dns.SYSTEM,
        dohProvider: (Int) -> Dns? = ::buildDohDns,
        fallbackChoice: Int = CLOUDFLARE,
    ): Dns? {
        if (choice != OFF) {
            val selected = dohProvider(choice) ?: return null
            return Dns { hostname ->
                val resolved = runCatching { selected.lookup(hostname) }
                    .getOrElse { systemDns.lookup(hostname) }
                preferIpv4First(resolved)
            }
        }
        if (!autoFallback) return null
        val fallbackDoh by lazy { dohProvider(fallbackChoice) }
        return Dns { hostname ->
            val systemResult = try {
                systemDns.lookup(hostname)
            } catch (e: UnknownHostException) {
                val doh = fallbackDoh ?: throw e
                return@Dns preferIpv4First(doh.lookup(hostname))
            }
            if (systemResult.isNotEmpty() && systemResult.all(::isHijackedAddress)) {
                val doh = fallbackDoh
                if (doh != null) {
                    val clean = runCatching { doh.lookup(hostname) }.getOrNull()
                    if (!clean.isNullOrEmpty() && clean.any { !isHijackedAddress(it) }) {
                        return@Dns preferIpv4First(clean)
                    }
                }
            }
            preferIpv4First(systemResult)
        }
    }

    /** Apply the selected DoH (plus automatic ISP-hijack fallback) to [builder]. */
    fun apply(
        builder: OkHttpClient.Builder,
        choice: Int,
        autoFallback: Boolean = false,
    ): OkHttpClient.Builder {
        val dns = createSmartDns(choice, autoFallback = autoFallback) ?: return builder
        return builder.dns(dns)
    }
}
