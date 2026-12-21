package dev.rustybucket.app

import android.content.Context
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Keeps the vault's biometric key (from Rust) encrypted by an AES-GCM Android
 * Keystore key that can only be used right after a strong biometric match.
 * The encrypted blob lives in SharedPreferences; the Keystore key never leaves
 * secure hardware and is invalidated when fingerprints are added or removed.
 *
 * Methods: status, enroll(secret, prompt), unlock(prompt) -> secret, disable.
 * Errors: "cancelled", "lockout", "invalidated", "not_enrolled", "unavailable", "failed".
 */
class BiometricChannel(private val activity: FragmentActivity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private companion object {
        const val CHANNEL = "rustybucket/biometric"
        const val KEY_ALIAS = "rustybucket_biometric_kek"
        const val PREFS = "rustybucket_biometric"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
    }

    private val prefs = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "status" -> result.success(
                    mapOf("available" to isAvailable(), "enrolled" to isEnrolled())
                )
                "enroll" -> enroll(call, result)
                "unlock" -> unlock(call, result)
                "disable" -> {
                    clear()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("failed", e.toString(), null)
        }
    }

    private fun isAvailable(): Boolean =
        BiometricManager.from(activity).canAuthenticate(BIOMETRIC_STRONG) ==
            BiometricManager.BIOMETRIC_SUCCESS

    private fun isEnrolled(): Boolean =
        prefs.contains("ct") && keyStore().containsAlias(KEY_ALIAS)

    private fun enroll(call: MethodCall, result: MethodChannel.Result) {
        if (!isAvailable()) return result.error("unavailable", null, null)
        val secret = call.argument<ByteArray>("secret")!!
        clear()
        val cipher = Cipher.getInstance(TRANSFORMATION).apply {
            init(Cipher.ENCRYPT_MODE, createKey())
        }
        prompt(call, cipher, result) { c ->
            val ct = c.doFinal(secret)
            prefs.edit()
                .putString("iv", Base64.encodeToString(c.iv, Base64.NO_WRAP))
                .putString("ct", Base64.encodeToString(ct, Base64.NO_WRAP))
                .apply()
            null
        }
    }

    private fun unlock(call: MethodCall, result: MethodChannel.Result) {
        if (!isEnrolled()) return result.error("not_enrolled", null, null)
        val iv = Base64.decode(prefs.getString("iv", null), Base64.NO_WRAP)
        val ct = Base64.decode(prefs.getString("ct", null), Base64.NO_WRAP)
        val cipher = Cipher.getInstance(TRANSFORMATION)
        try {
            cipher.init(Cipher.DECRYPT_MODE, existingKey(), GCMParameterSpec(128, iv))
        } catch (e: KeyPermanentlyInvalidatedException) {
            // Biometrics changed since enrollment: the key is gone for good.
            clear()
            return result.error("invalidated", null, null)
        }
        prompt(call, cipher, result) { c -> c.doFinal(ct) }
    }

    /** Shows the system prompt bound to [cipher]; [onSuccess] runs with the unlocked cipher. */
    private fun prompt(
        call: MethodCall,
        cipher: Cipher,
        result: MethodChannel.Result,
        onSuccess: (Cipher) -> Any?,
    ) {
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(call.argument<String>("title") ?: "")
            .setSubtitle(call.argument<String>("subtitle"))
            .setNegativeButtonText(call.argument<String>("cancel") ?: "Cancel")
            .setAllowedAuthenticators(BIOMETRIC_STRONG)
            .setConfirmationRequired(false)
            .build()
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult) {
                try {
                    result.success(onSuccess(r.cryptoObject!!.cipher!!))
                } catch (e: Exception) {
                    result.error("failed", e.toString(), null)
                }
            }

            override fun onAuthenticationError(code: Int, msg: CharSequence) {
                val error = when (code) {
                    BiometricPrompt.ERROR_USER_CANCELED,
                    BiometricPrompt.ERROR_NEGATIVE_BUTTON,
                    BiometricPrompt.ERROR_CANCELED -> "cancelled"
                    BiometricPrompt.ERROR_LOCKOUT,
                    BiometricPrompt.ERROR_LOCKOUT_PERMANENT -> "lockout"
                    else -> "failed"
                }
                result.error(error, msg.toString(), null)
            }
            // onAuthenticationFailed (non-matching finger): the prompt stays open and retries.
        }
        BiometricPrompt(activity, ContextCompat.getMainExecutor(activity), callback)
            .authenticate(info, BiometricPrompt.CryptoObject(cipher))
    }

    private fun keyStore() = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    private fun existingKey(): SecretKey = keyStore().getKey(KEY_ALIAS, null) as SecretKey

    private fun createKey(): SecretKey {
        val spec = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setUserAuthenticationRequired(true)
            .setInvalidatedByBiometricEnrollment(true)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    // Every use needs a fresh strong-biometric authentication.
                    setUserAuthenticationParameters(0, KeyProperties.AUTH_BIOMETRIC_STRONG)
                } else {
                    @Suppress("DEPRECATION")
                    setUserAuthenticationValidityDurationSeconds(-1)
                }
            }
            .build()
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            .apply { init(spec) }
            .generateKey()
    }

    private fun clear() {
        prefs.edit().clear().apply()
        val ks = keyStore()
        if (ks.containsAlias(KEY_ALIAS)) ks.deleteEntry(KEY_ALIAS)
    }
}
