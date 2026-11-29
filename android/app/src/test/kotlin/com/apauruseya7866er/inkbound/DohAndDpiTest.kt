package com.apauruseya7866er.inkbound

import com.apauruseya7866er.inkbound.cloudstream.Doh
import okhttp3.Dns
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.net.Inet4Address
import java.net.InetAddress
import java.net.Socket
import java.net.UnknownHostException

class DohAndDpiTest {

    @Test
    fun `identifies hijacked bogon and loopback addresses`() {
        assertTrue(Doh.isHijackedAddress(InetAddress.getByName("127.0.0.1")))
        assertTrue(Doh.isHijackedAddress(InetAddress.getByName("0.0.0.0")))
        assertTrue(Doh.isHijackedAddress(InetAddress.getByName("10.0.0.1")))
        assertTrue(Doh.isHijackedAddress(InetAddress.getByName("192.168.1.1")))
        assertTrue(Doh.isHijackedAddress(InetAddress.getByName("169.254.1.1")))
        assertFalse(Doh.isHijackedAddress(InetAddress.getByName("104.21.48.1")))
        assertFalse(Doh.isHijackedAddress(InetAddress.getByName("1.1.1.1")))
    }

    @Test
    fun `orders IPv4 addresses ahead of IPv6`() {
        val v6 = InetAddress.getByName("2606:4700::6815:3001")
        val v4 = InetAddress.getByName("104.21.48.1")
        val ordered = Doh.preferIpv4First(listOf(v6, v4))
        assertTrue(ordered.first() is Inet4Address)
        assertEquals(v4, ordered[0])
        assertEquals(v6, ordered[1])
    }

    @Test
    fun `smartDns falls back to DoH when system DNS is hijacked or throws`() {
        val publicIp = InetAddress.getByName("104.21.48.1")
        val dohStub = Dns { listOf(publicIp) }

        val hijackedDns = Doh.createSmartDns(
            choice = Doh.OFF,
            autoFallback = true,
            systemDns = Dns { listOf(InetAddress.getByName("127.0.0.1")) },
            dohProvider = { dohStub },
        )
        assertNotNull(hijackedDns)
        assertEquals(listOf(publicIp), hijackedDns!!.lookup("example.com"))

        val failingDns = Doh.createSmartDns(
            choice = Doh.OFF,
            autoFallback = true,
            systemDns = Dns { throw UnknownHostException("ISP blocked") },
            dohProvider = { dohStub },
        )
        assertNotNull(failingDns)
        assertEquals(listOf(publicIp), failingDns!!.lookup("example.com"))
    }

    @Test
    fun `FragmentingOutputStream splits initial TLS ClientHello into multiple chunks`() {
        val chunks = mutableListOf<ByteArray>()
        val backing = object : ByteArrayOutputStream() {
            override fun write(b: ByteArray, off: Int, len: Int) {
                chunks.add(b.copyOfRange(off, off + len))
                super.write(b, off, len)
            }
        }
        var noDelaySet = false
        val fakeSocket = object : Socket() {
            override fun setTcpNoDelay(on: Boolean) {
                noDelaySet = on
            }
        }

        val payload = ByteArray(100) { i -> i.toByte() }
        payload[0] = 0x16.toByte()
        payload[1] = 0x03.toByte()
        payload[2] = 0x01.toByte()

        assertTrue(FragmentingOutputStream.isTlsClientHello(payload, 0, payload.size))
        assertFalse(FragmentingOutputStream.isTlsClientHello("GET / HTTP/1.1\r\n".toByteArray(), 0, 16))

        val out = FragmentingOutputStream(backing, fakeSocket, firstChunkBytes = 3, interChunkPauseMs = 0L)
        out.write(payload, 0, payload.size)

        assertTrue(noDelaySet)
        assertEquals(3, chunks.size)
        assertEquals(3, chunks[0].size)
        assertEquals(32, chunks[1].size)
        assertEquals(65, chunks[2].size)
        assertArrayEquals(payload, backing.toByteArray())
    }
}
