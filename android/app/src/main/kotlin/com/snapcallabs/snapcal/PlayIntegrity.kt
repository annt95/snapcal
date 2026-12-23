package com.snapcallabs.snapcal

import android.content.Context
import android.util.Base64
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.StandardIntegrityException
import com.google.android.play.core.integrity.StandardIntegrityManager.PrepareIntegrityTokenRequest
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenProvider
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenRequest
import com.google.android.play.core.integrity.model.StandardIntegrityErrorCode
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

/**
 * Play Integrity standard requests: prepare a token provider once, then ask it
 * for a token bound to a hash of the request
 * (https://developer.android.com/google/play/integrity/standard).
 * Prepared only when first needed: preparations count against the daily quota.
 */
class PlayIntegrity(private val context: Context) {
    private companion object {
        // Outlives the activity, so a recreation does not spend another
        // preparation. It was made with the application context: nothing leaks.
        var provider: StandardIntegrityTokenProvider? = null
    }

    fun token(call: MethodCall, result: MethodChannel.Result) {
        val project = call.argument<Number>("cloudProjectNumber")?.toLong()
        val payload = call.argument<String>("payload")
        if (project == null || payload == null) {
            result.error("failed", null, null)
            return
        }
        // The proxy computes the same (`requestHashFor` in backend/src/integrity.ts).
        val hash = Base64.encodeToString(
            MessageDigest.getInstance("SHA-256").digest(payload.toByteArray(Charsets.UTF_8)),
            Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING,
        )
        request(project, hash, result, mayPrepareAgain = true)
    }

    private fun request(
        project: Long,
        hash: String,
        result: MethodChannel.Result,
        mayPrepareAgain: Boolean,
    ) {
        val ready = provider
        if (ready == null) {
            IntegrityManagerFactory.createStandard(context)
                .prepareIntegrityToken(
                    PrepareIntegrityTokenRequest.builder().setCloudProjectNumber(project).build(),
                )
                .addOnSuccessListener {
                    provider = it
                    request(project, hash, result, mayPrepareAgain = false)
                }
                .addOnFailureListener { fail(it, result) }
            return
        }
        ready.request(StandardIntegrityTokenRequest.builder().setRequestHash(hash).build())
            .addOnSuccessListener { result.success(it.token()) }
            .addOnFailureListener {
                // An expired provider is replaced once
                // (https://developer.android.com/google/play/integrity/error-codes).
                if (mayPrepareAgain && code(it) == StandardIntegrityErrorCode.INTEGRITY_TOKEN_PROVIDER_INVALID) {
                    provider = null
                    request(project, hash, result, mayPrepareAgain = false)
                } else {
                    fail(it, result)
                }
            }
    }

    private fun code(e: Exception): Int? = (e as? StandardIntegrityException)?.errorCode

    /** Only a fixed word crosses the channel, never the exception text. */
    private fun fail(e: Exception, result: MethodChannel.Result) {
        val kind = when (code(e)) {
            StandardIntegrityErrorCode.NETWORK_ERROR -> "network"
            StandardIntegrityErrorCode.API_NOT_AVAILABLE,
            StandardIntegrityErrorCode.PLAY_STORE_NOT_FOUND,
            StandardIntegrityErrorCode.PLAY_STORE_VERSION_OUTDATED,
            StandardIntegrityErrorCode.PLAY_SERVICES_NOT_FOUND,
            StandardIntegrityErrorCode.PLAY_SERVICES_VERSION_OUTDATED,
            StandardIntegrityErrorCode.CANNOT_BIND_TO_SERVICE,
            StandardIntegrityErrorCode.APP_NOT_INSTALLED,
            StandardIntegrityErrorCode.APP_UID_MISMATCH,
            -> "unsupported"
            else -> "failed"
        }
        result.error(kind, null, null)
    }
}
