package dev.satanshumishra.field_notes

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class PictureFileProvider : FileProvider()

class ClipboardImageBridge(private val context: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            handle(call, result)
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasImage" -> answerHasImage(result)
            "image" -> answerImage(result)
            "writePng" -> answerWritePng(call, result)
            else -> result.notImplemented()
        }
    }

    private fun answerHasImage(result: MethodChannel.Result) {
        try {
            result.success(firstImage() != null)
        } catch (error: SecurityException) {
            result.error("unreadable", error.message, null)
        }
    }

    private fun answerImage(result: MethodChannel.Result) {
        val image: Pair<Uri, String>?
        try {
            image = firstImage()
        } catch (error: SecurityException) {
            result.error("unreadable", error.message, null)
            return
        }
        if (image == null) {
            result.success(null)
            return
        }
        val (uri, mime) = image
        reader.execute { readImage(uri, mime, result) }
    }

    private fun readImage(uri: Uri, mime: String, result: MethodChannel.Result) {
        val bytes: ByteArray? = try {
            context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
        } catch (error: Exception) {
            mainHandler.post { result.error("unreadable", error.message, null) }
            return
        } catch (error: OutOfMemoryError) {
            mainHandler.post { result.error("unreadable", error.message, null) }
            return
        }
        mainHandler.post {
            if (bytes == null) {
                result.error("unreadable", "The clipboard image could not be opened.", null)
            } else {
                result.success(mapOf("bytes" to bytes, "mime" to mime))
            }
        }
    }

    private fun answerWritePng(call: MethodCall, result: MethodChannel.Result) {
        val png = call.argument<ByteArray>("bytes")
        if (png == null || !isPng(png)) {
            result.error("bad-arguments", "writePng expects PNG bytes under \"bytes\"", null)
            return
        }
        reader.execute { writePng(png, result) }
    }

    private fun writePng(png: ByteArray, result: MethodChannel.Result) {
        val uri: Uri = try {
            val folder = File(context.cacheDir, PICTURE_FOLDER)
            if (!folder.isDirectory && !folder.mkdirs()) {
                throw IOException("The picture folder could not be made.")
            }
            val file = File(folder, PICTURE_FILE)
            file.writeBytes(png)
            FileProvider.getUriForFile(context, "${context.packageName}$PICTURE_AUTHORITY_SUFFIX", file)
        } catch (error: IOException) {
            mainHandler.post { result.error("unwritable", error.message, null) }
            return
        } catch (error: IllegalArgumentException) {
            mainHandler.post { result.error("unwritable", error.message, null) }
            return
        }
        mainHandler.post { placeOnClipboard(uri, result) }
    }

    private fun placeOnClipboard(uri: Uri, result: MethodChannel.Result) {
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
        if (clipboard == null) {
            result.success(false)
            return
        }
        try {
            clipboard.setPrimaryClip(ClipData.newUri(context.contentResolver, PICTURE_LABEL, uri))
            result.success(true)
        } catch (error: SecurityException) {
            result.error("unwritable", error.message, null)
        }
    }

    private fun isPng(bytes: ByteArray): Boolean =
        bytes.size > PNG_SIGNATURE.size &&
            PNG_SIGNATURE.indices.all { bytes[it] == PNG_SIGNATURE[it] }

    private fun firstImage(): Pair<Uri, String>? {
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            ?: return null
        val clip = clipboard.primaryClip ?: return null
        for (index in 0 until clip.itemCount) {
            val uri = clip.getItemAt(index).uri ?: continue
            val mime = context.contentResolver.getType(uri) ?: continue
            if (mime.startsWith("image/")) {
                return Pair(uri, mime)
            }
        }
        return null
    }

    companion object {
        const val CHANNEL = "field_notes/clipboard_image"
        const val PICTURE_AUTHORITY_SUFFIX = ".pictures"
        private const val PICTURE_FOLDER = "pictures"
        private const val PICTURE_FILE = "Field Notes meadow.png"
        private const val PICTURE_LABEL = "Field Notes meadow"
        private val PNG_SIGNATURE = byteArrayOf(
            0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        )
        private val reader: ExecutorService = Executors.newSingleThreadExecutor()
    }
}
