package dev.rustybucket.app

import android.app.Activity
import android.content.Intent
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.ClearTokenRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.Scope
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Google Drive access for sync through Play Services'
 * AuthorizationClient: the account picker and consent appear once, after that
 * 1-hour access tokens come silently. Nothing is stored here; Play Services
 * keeps the grant.
 *
 * Methods: available -> bool, authorize(interactive) -> access token,
 * clear(token) (a token Google refused, so the next authorize gets a new one).
 * Errors: "needs_user" (silent, but Google wants the user), "cancelled", "failed".
 */
class GoogleAuthChannel(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "rustybucket/google"
        const val REQUEST = 0x6d72
        const val SCOPE = "https://www.googleapis.com/auth/drive.appdata"
    }

    /** The interactive authorize waiting for the consent screen's result. */
    private var pending: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "available" -> result.success(
                GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity) ==
                    ConnectionResult.SUCCESS
            )
            "authorize" -> authorize(call.argument<Boolean>("interactive") == true, result)
            "clear" -> {
                val token = call.argument<String>("token") ?: return result.success(null)
                Identity.getAuthorizationClient(activity)
                    .clearToken(ClearTokenRequest.builder().setToken(token).build())
                    .addOnCompleteListener { result.success(null) }
            }
            else -> result.notImplemented()
        }
    }

    private fun authorize(interactive: Boolean, result: MethodChannel.Result) {
        val request = AuthorizationRequest.builder()
            .setRequestedScopes(listOf(Scope(SCOPE)))
            .build()
        Identity.getAuthorizationClient(activity).authorize(request)
            .addOnSuccessListener { r ->
                val intent = r.pendingIntent
                if (r.hasResolution() && intent != null) {
                    if (!interactive) {
                        result.error("needs_user", null, null)
                        return@addOnSuccessListener
                    }
                    pending?.error("cancelled", null, null)
                    pending = result
                    try {
                        activity.startIntentSenderForResult(intent.intentSender, REQUEST, null, 0, 0, 0)
                    } catch (e: Exception) {
                        pending = null
                        result.error("failed", e.message, null)
                    }
                } else {
                    result.success(r.accessToken)
                }
            }
            .addOnFailureListener { e -> result.error("failed", e.message, null) }
    }

    /** From MainActivity.onActivityResult; true if it was ours. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val result = pending ?: return true
        pending = null
        if (resultCode != Activity.RESULT_OK) {
            result.error("cancelled", null, null)
            return true
        }
        try {
            val r = Identity.getAuthorizationClient(activity).getAuthorizationResultFromIntent(data)
            result.success(r.accessToken)
        } catch (e: Exception) {
            result.error("failed", e.message, null)
        }
        return true
    }
}
