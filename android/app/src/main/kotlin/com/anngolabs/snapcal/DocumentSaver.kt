package com.anngolabs.snapcal

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

/**
 * Saves bytes to a document the user places with the system "save as" screen
 * (Storage Access Framework). It needs no permission, and the app gets access
 * to that one document only.
 */
class DocumentSaver(private val activity: Activity) {
    private companion object {
        // Far from the codes image_picker uses: plugins share this activity.
        const val REQUEST_CODE = 0x5AC1
    }

    private class Pending(val bytes: ByteArray, val result: MethodChannel.Result)

    private var pending: Pending? = null

    /** Answers true when saved, false when the user backed out, else an error. */
    fun save(call: MethodCall, result: MethodChannel.Result) {
        val name = call.argument<String>("name")
        val mimeType = call.argument<String>("mimeType")
        val bytes = call.argument<ByteArray>("bytes")
        if (name == null || mimeType == null || bytes == null) {
            result.error("failed", null, null)
            return
        }
        // Every call must be answered: a newer one replaces an unanswered one.
        pending?.result?.success(false)
        pending = Pending(bytes, result)
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(mimeType)
            .putExtra(Intent.EXTRA_TITLE, name)
        try {
            activity.startActivityForResult(intent, REQUEST_CODE)
        } catch (_: ActivityNotFoundException) {
            pending = null
            result.error("failed", null, null)
        }
    }

    /** True when the result belonged to [save]. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val uri = data?.data
        val waiting = pending
        if (waiting == null) {
            // Android restarted the app behind the "save as" screen: the text
            // is gone, and the new document would stay behind empty.
            if (resultCode == Activity.RESULT_OK && uri != null) {
                thread { deleteIfEmpty(uri) }
            }
            return true
        }
        pending = null
        if (resultCode != Activity.RESULT_OK || uri == null) {
            waiting.result.success(false)
            return true
        }
        // The document may live in a cloud folder: never write on the UI thread.
        thread {
            val saved = try {
                // "t": replacing a longer file must not keep its old tail.
                val out = activity.contentResolver.openOutputStream(uri, "wt")
                out?.use { it.write(waiting.bytes) }
                out != null
            } catch (_: Exception) {
                // Providers are other apps and may throw anything.
                false
            }
            activity.runOnUiThread {
                if (saved) {
                    waiting.result.success(true)
                } else {
                    waiting.result.error("failed", null, null)
                }
            }
        }
        return true
    }

    /** Leaves any document alone that has content or an unknown size. */
    private fun deleteIfEmpty(uri: Uri) {
        try {
            val resolver = activity.contentResolver
            val size = resolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use {
                if (it.moveToFirst() && !it.isNull(0)) it.getLong(0) else null
            }
            if (size == 0L) DocumentsContract.deleteDocument(resolver, uri)
        } catch (_: Exception) {
            // Best effort: providers are other apps and may throw anything.
        }
    }
}
