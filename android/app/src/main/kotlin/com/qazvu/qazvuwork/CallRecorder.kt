package com.qazvu.qazvuwork

import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import com.cloudwebrtc.webrtc.audio.LocalAudioTrack
import org.webrtc.AudioTrack
import org.webrtc.AudioTrackSink
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Mixes my microphone and the other person's voice into one mono WAV file. */
class CallRecorder(private val file: File) {
    @Volatile var micMuted = false
    @Volatile var paused = false // on hold

    private val mine = ArrayDeque<Short>()
    private val theirs = ArrayDeque<Short>()
    private val lock = Any()
    private var out: RandomAccessFile? = null
    private var bytes = 0

    private var localTrack: LocalAudioTrack? = null
    private var remoteTrack: AudioTrack? = null

    private val mineSink = AudioTrackSink { data, bits, rate, channels, frames, _ ->
        add(mine, data, bits, rate, channels, frames, micMuted || paused)
    }
    private val theirsSink = AudioTrackSink { data, bits, rate, channels, frames, _ ->
        add(theirs, data, bits, rate, channels, frames, paused)
    }

    fun start(localId: String, remoteId: String) {
        val plugin = FlutterWebRTCPlugin.sharedSingleton
        val local = plugin.getLocalTrack(localId) as LocalAudioTrack
        val remote = plugin.getRemoteTrack(remoteId) as AudioTrack
        out = RandomAccessFile(file, "rw").apply { write(ByteArray(HEADER)) }
        local.addSink(mineSink)
        localTrack = local
        remote.addSink(theirsSink)
        remoteTrack = remote
    }

    /** Must be called before the peer connection is closed. */
    fun stop(): String? {
        try {
            localTrack?.removeSink(mineSink)
            remoteTrack?.removeSink(theirsSink)
        } catch (e: Exception) {
            // Track already gone.
        }
        synchronized(lock) {
            val target = out ?: return null
            write(maxOf(mine.size, theirs.size))
            target.seek(0)
            target.write(header(bytes))
            target.close()
            out = null
        }
        return file.path
    }

    /** Downsamples one 10 ms chunk of 16-bit PCM to 16 kHz mono and queues it. */
    private fun add(
        queue: ArrayDeque<Short>, data: ByteBuffer, bits: Int, rate: Int,
        channels: Int, frames: Int, silent: Boolean,
    ) {
        if (bits != 16 || channels < 1) return
        val pcm = data.duplicate().order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
        val count = minOf(frames, pcm.remaining() / channels)
        val wanted = count * RATE / rate
        synchronized(lock) {
            if (out == null) return
            for (i in 0 until wanted) {
                val from = i * count / wanted
                val to = maxOf(from + 1, (i + 1) * count / wanted)
                var sum = 0
                for (f in from until to) sum += pcm.get(f * channels).toInt()
                queue.addLast(if (silent) 0 else (sum / (to - from)).toShort())
            }
            // Write what both sides have; don't wait more than 0.5 s for a quiet side.
            write(maxOf(minOf(mine.size, theirs.size), maxOf(mine.size, theirs.size) - RATE / 2))
        }
    }

    private fun write(samples: Int) {
        val target = out ?: return
        if (samples <= 0) return
        val chunk = ByteBuffer.allocate(samples * 2).order(ByteOrder.LITTLE_ENDIAN)
        repeat(samples) {
            val sum = (mine.removeFirstOrNull()?.toInt() ?: 0) + (theirs.removeFirstOrNull()?.toInt() ?: 0)
            chunk.putShort(sum.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort())
        }
        target.write(chunk.array())
        bytes += samples * 2
    }

    private fun header(size: Int): ByteArray =
        ByteBuffer.allocate(HEADER).order(ByteOrder.LITTLE_ENDIAN).apply {
            put("RIFF".toByteArray()); putInt(36 + size); put("WAVE".toByteArray())
            put("fmt ".toByteArray()); putInt(16); putShort(1); putShort(1)
            putInt(RATE); putInt(RATE * 2); putShort(2); putShort(16)
            put("data".toByteArray()); putInt(size)
        }.array()

    private companion object {
        const val RATE = 16000
        const val HEADER = 44
    }
}
