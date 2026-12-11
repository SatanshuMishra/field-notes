package dev.satanshumishra.field_notes

import android.content.ContentResolver
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class PictureSaver(private val context: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            handle(call, result)
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            SAVE_PICTURE -> answerSave(call, result)
            else -> result.notImplemented()
        }
    }

    private fun answerSave(call: MethodCall, result: MethodChannel.Result) {
        val png = call.argument<ByteArray>("bytes")
        val name = call.argument<String>("name")
        if (png == null || !isPng(png) || name == null || !FILE_NAME.matches(name)) {
            result.error(
                "bad-arguments",
                "savePicture expects PNG bytes under \"bytes\" and a PNG file name under \"name\"",
                null,
            )
            return
        }
        writer.execute { save(png, name, result) }
    }

    private fun save(png: ByteArray, name: String, result: MethodChannel.Result) {
        val resolver = context.contentResolver
        val details = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, PNG_MIME)
            put(MediaStore.Images.Media.RELATIVE_PATH, PICTURE_FOLDER)
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri: Uri? = try {
            resolver.insert(collection, details)
        } catch (error: SecurityException) {
            mainHandler.post { result.error("unwritable", error.message, null) }
            return
        } catch (error: IllegalArgumentException) {
            mainHandler.post { result.error("unwritable", error.message, null) }
            return
        }
        if (uri == null) {
            mainHandler.post { result.error("unwritable", "The picture could not be added to Pictures.", null) }
            return
        }
        val failure: String? = try {
            val stream = resolver.openOutputStream(uri)
            if (stream == null) {
                "The picture file could not be opened."
            } else {
                stream.use { it.write(png) }
                null
            }
        } catch (error: IOException) {
            error.message ?: "The picture could not be written."
        } catch (error: SecurityException) {
            error.message ?: "The picture could not be written."
        }
        if (failure != null) {
            discard(resolver, uri)
            mainHandler.post { result.error("unwritable", failure, null) }
            return
        }
        val published = ContentValues().apply {
            put(MediaStore.Images.Media.IS_PENDING, 0)
        }
        resolver.update(uri, published, null, null)
        mainHandler.post { result.success(true) }
    }

    private fun discard(resolver: ContentResolver, uri: Uri) {
        try {
            resolver.delete(uri, null, null)
        } catch (error: SecurityException) {
            android.util.Log.w(TAG, "An unfinished picture could not be removed.")
        }
    }

    private fun isPng(bytes: ByteArray): Boolean =
        bytes.size > PNG_SIGNATURE.size &&
            PNG_SIGNATURE.indices.all { bytes[it] == PNG_SIGNATURE[it] }

    companion object {
        const val CHANNEL = "field_notes/picture_saver"
        private const val SAVE_PICTURE = "savePicture"
        private const val PNG_MIME = "image/png"
        private const val TAG = "FieldNotesPictures"
        private val PICTURE_FOLDER = "${Environment.DIRECTORY_PICTURES}${File.separator}Field Notes"
        private val FILE_NAME = Regex("[A-Za-z0-9 ._-]{1,120}\\.png")
        private val PNG_SIGNATURE = byteArrayOf(
            0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        )
        private val writer: ExecutorService = Executors.newSingleThreadExecutor()
    }
}
