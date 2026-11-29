package com.apauruseya7866er.inkbound

import java.io.FilterOutputStream
import java.io.InputStream
import java.io.OutputStream
import java.net.InetAddress
import java.net.Socket
import java.net.SocketAddress
import java.nio.channels.SocketChannel
import javax.net.SocketFactory

/**
 * A [SocketFactory] for OkHttp's DPI-fallback retry path.
 *
 * Many Asian / Indian ISPs (e.g. Jio, Airtel) allow DoH DNS resolution to
 * succeed but block domains via TLS SNI Deep Packet Inspection (resetting or
 * dropping the connection as soon as the `ClientHello` packet carries the
 * blocked hostname).
 *
 * Wrapping the TCP socket in a delegating [Socket] (without exposing the raw OS
 * `FileDescriptor` on the outer `Socket` instance) keeps Android's default
 * Conscrypt `SSLSocketFactory` / TLS fingerprint intact via `ConscryptEngineSocket`,
 * while letting [FragmentingOutputStream] split the initial TLS `ClientHello`
 * write into small TCP segments with `TCP_NODELAY` enabled so stateless SNI
 * inspectors fail to match the hostname.
 */
internal class DpiBypassSocketFactory(
    private val delegate: SocketFactory = getDefault(),
    private val firstChunkBytes: Int = 3,
    private val interChunkPauseMs: Long = 2L,
) : SocketFactory() {

    override fun createSocket(): Socket =
        FragmentingSocket(delegate.createSocket(), firstChunkBytes, interChunkPauseMs)

    override fun createSocket(host: String?, port: Int): Socket =
        FragmentingSocket(delegate.createSocket(host, port), firstChunkBytes, interChunkPauseMs)

    override fun createSocket(
        host: String?,
        port: Int,
        localHost: InetAddress?,
        localPort: Int,
    ): Socket = FragmentingSocket(
        delegate.createSocket(host, port, localHost, localPort),
        firstChunkBytes,
        interChunkPauseMs,
    )

    override fun createSocket(host: InetAddress?, port: Int): Socket =
        FragmentingSocket(delegate.createSocket(host, port), firstChunkBytes, interChunkPauseMs)

    override fun createSocket(
        address: InetAddress?,
        port: Int,
        localAddress: InetAddress?,
        localPort: Int,
    ): Socket = FragmentingSocket(
        delegate.createSocket(address, port, localAddress, localPort),
        firstChunkBytes,
        interChunkPauseMs,
    )
}

internal class FragmentingSocket(
    private val inner: Socket,
    private val firstChunkBytes: Int = 3,
    private val interChunkPauseMs: Long = 2L,
) : Socket() {

    @Volatile
    private var fragmentingOut: OutputStream? = null

    override fun connect(endpoint: SocketAddress?) = inner.connect(endpoint)

    override fun connect(endpoint: SocketAddress?, timeout: Int) = inner.connect(endpoint, timeout)

    override fun bind(bindpoint: SocketAddress?) = inner.bind(bindpoint)

    override fun getInetAddress(): InetAddress? = inner.inetAddress

    override fun getLocalAddress(): InetAddress = inner.localAddress

    override fun getPort(): Int = inner.port

    override fun getLocalPort(): Int = inner.localPort

    override fun getRemoteSocketAddress(): SocketAddress? = inner.remoteSocketAddress

    override fun getLocalSocketAddress(): SocketAddress? = inner.localSocketAddress

    override fun getChannel(): SocketChannel? = null

    override fun getInputStream(): InputStream = inner.getInputStream()

    override fun getOutputStream(): OutputStream {
        fragmentingOut?.let { return it }
        return FragmentingOutputStream(
            inner.getOutputStream(),
            inner,
            firstChunkBytes,
            interChunkPauseMs,
        ).also { fragmentingOut = it }
    }

    override fun setTcpNoDelay(on: Boolean) = inner.setTcpNoDelay(on)

    override fun getTcpNoDelay(): Boolean = inner.getTcpNoDelay()

    override fun setSoLinger(on: Boolean, linger: Int) = inner.setSoLinger(on, linger)

    override fun getSoLinger(): Int = inner.getSoLinger()

    override fun sendUrgentData(data: Int) = inner.sendUrgentData(data)

    override fun setOOBInline(on: Boolean) = inner.setOOBInline(on)

    override fun getOOBInline(): Boolean = inner.getOOBInline()

    override fun setSoTimeout(timeout: Int) = inner.setSoTimeout(timeout)

    override fun getSoTimeout(): Int = inner.getSoTimeout()

    override fun setSendBufferSize(size: Int) = inner.setSendBufferSize(size)

    override fun getSendBufferSize(): Int = inner.getSendBufferSize()

    override fun setReceiveBufferSize(size: Int) = inner.setReceiveBufferSize(size)

    override fun getReceiveBufferSize(): Int = inner.getReceiveBufferSize()

    override fun setKeepAlive(on: Boolean) = inner.setKeepAlive(on)

    override fun getKeepAlive(): Boolean = inner.getKeepAlive()

    override fun setTrafficClass(tc: Int) = inner.setTrafficClass(tc)

    override fun getTrafficClass(): Int = inner.getTrafficClass()

    override fun setReuseAddress(on: Boolean) = inner.setReuseAddress(on)

    override fun getReuseAddress(): Boolean = inner.getReuseAddress()

    override fun close() = inner.close()

    override fun shutdownInput() = inner.shutdownInput()

    override fun shutdownOutput() = inner.shutdownOutput()

    override fun isConnected(): Boolean = inner.isConnected

    override fun isBound(): Boolean = inner.isBound

    override fun isClosed(): Boolean = inner.isClosed

    override fun isInputShutdown(): Boolean = inner.isInputShutdown

    override fun isOutputShutdown(): Boolean = inner.isOutputShutdown

    override fun setPerformancePreferences(connectionTime: Int, latency: Int, bandwidth: Int) =
        inner.setPerformancePreferences(connectionTime, latency, bandwidth)
}

internal class FragmentingOutputStream(
    out: OutputStream,
    private val socket: Socket,
    private val firstChunkBytes: Int = 3,
    private val interChunkPauseMs: Long = 2L,
) : FilterOutputStream(out) {

    private var splitFirstRecord = true

    override fun write(b: Int) {
        out.write(b)
    }

    override fun write(b: ByteArray, off: Int, len: Int) {
        if (splitFirstRecord && isTlsClientHello(b, off, len)) {
            splitFirstRecord = false
            runCatching { socket.tcpNoDelay = true }
            val split1 = firstChunkBytes.coerceIn(1, len - 1)
            out.write(b, off, split1)
            out.flush()
            if (interChunkPauseMs > 0) {
                runCatching { Thread.sleep(interChunkPauseMs) }
            }
            val remaining = len - split1
            // Also split around the SNI extension region (~35 bytes in) when
            // the ClientHello is large enough.
            if (remaining > 40) {
                val split2 = 32
                out.write(b, off + split1, split2)
                out.flush()
                if (interChunkPauseMs > 0) {
                    runCatching { Thread.sleep(interChunkPauseMs) }
                }
                out.write(b, off + split1 + split2, remaining - split2)
            } else {
                out.write(b, off + split1, remaining)
            }
            out.flush()
            return
        }
        out.write(b, off, len)
    }

    companion object {
        internal fun isTlsClientHello(b: ByteArray, off: Int, len: Int): Boolean =
            len >= 5 &&
                b[off] == 0x16.toByte() &&
                b[off + 1] == 0x03.toByte()
    }
}
