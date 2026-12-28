package com.mmstudio.lablink

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private fun sessionKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey("session", null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance("AES", "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder("session",
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes("GCM").setEncryptionPaddings("NoPadding").build())
        return generator.generateKey()
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val prefs = getSharedPreferences("lablink", MODE_PRIVATE)
        MethodChannel(engine.dartExecutor.binaryMessenger, "lablink/session")
            .setMethodCallHandler { call, result ->
                try {
                    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                    when (call.method) {
                        "write" -> {
                            cipher.init(Cipher.ENCRYPT_MODE, sessionKey())
                            val bytes = cipher.iv + cipher.doFinal((call.arguments as String).toByteArray())
                            prefs.edit().putString("token", Base64.encodeToString(bytes, Base64.NO_WRAP)).apply()
                            result.success(null)
                        }
                        "read" -> {
                            val saved = prefs.getString("token", null)
                            if (saved == null) result.success(null)
                            else {
                                val bytes = Base64.decode(saved, Base64.NO_WRAP)
                                cipher.init(Cipher.DECRYPT_MODE, sessionKey(), GCMParameterSpec(128, bytes, 0, 12))
                                result.success(String(cipher.doFinal(bytes, 12, bytes.size - 12)))
                            }
                        }
                        "clear" -> { prefs.edit().clear().apply(); result.success(null) }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    prefs.edit().clear().apply()
                    result.error("storage", "Session storage unavailable", null)
                }
            }
    }
}
