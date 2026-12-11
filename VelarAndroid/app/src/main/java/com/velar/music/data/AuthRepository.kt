package com.velar.music.data

import android.content.Context
import com.velar.music.BuildConfig
import com.velar.music.model.UserProfile
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.net.URLEncoder

@Serializable
data class StoredSession(
    val accessToken: String,
    val refreshToken: String,
    val userId: String,
    val email: String? = null,
    val expiresAtMillis: Long? = null
)

@Serializable
private data class SupabaseAuthResponse(
    @SerialName("access_token") val accessToken: String,
    @SerialName("refresh_token") val refreshToken: String,
    @SerialName("expires_in") val expiresIn: Long? = null,
    val user: SupabaseUser
)

@Serializable
private data class SupabaseUser(
    val id: String,
    val email: String? = null
)

@Serializable
private data class InviteRow(
    val code: String,
    @SerialName("is_active") val isActive: Boolean? = null,
    @SerialName("uses_remaining") val usesRemaining: Int? = null,
    val tier: String? = null
)

class AuthRepository(context: Context) {
    private val prefs = context.getSharedPreferences("velar_auth_prefs", Context.MODE_PRIVATE)
    private val client = OkHttpClient()
    private val json = Json { ignoreUnknownKeys = true }
    private val jsonMediaType = "application/json; charset=utf-8".toMediaType()

    private val _session = MutableStateFlow<StoredSession?>(null)
    val session: StateFlow<StoredSession?> = _session.asStateFlow()

    private val _profile = MutableStateFlow<UserProfile?>(null)
    val profile: StateFlow<UserProfile?> = _profile.asStateFlow()

    private val _isLoading = MutableStateFlow(true)
    val isLoading: StateFlow<Boolean> = _isLoading.asStateFlow()

    private val _errorMessage = MutableStateFlow<String?>(null)
    val errorMessage: StateFlow<String?> = _errorMessage.asStateFlow()

    private val masterInviteCodes = setOf(
        "VELAR-VIP", "VELAR-2026", "VELAR-FLAC", "VELAR-PASSKEY",
        "HI-RES-24BIT", "ORBIT-VIP", "ORBIT-2026", "ORBIT-PASSKEY",
        "AUDIOPHILE", "PRIVATE-ACCESS", "SOUND-STUDIO"
    )

    val isConfigured: Boolean
        get() = BuildConfig.SUPABASE_URL.isNotBlank() &&
            !BuildConfig.SUPABASE_URL.contains("your-project") &&
            BuildConfig.SUPABASE_ANON_KEY.isNotBlank() &&
            !BuildConfig.SUPABASE_ANON_KEY.contains("your-anon-key")

    suspend fun restoreSession() {
        _isLoading.value = true
        try {
            val raw = prefs.getString("session_json", null)
            val stored = raw?.let { runCatching { json.decodeFromString<StoredSession>(it) }.getOrNull() }
            if (stored != null) {
                _session.value = stored
                val exp = stored.expiresAtMillis
                if (exp != null && exp - System.currentTimeMillis() < 120_000L) {
                    refreshSession()
                }
                fetchProfile()
            } else {
                _session.value = null
                _profile.value = null
            }
        } finally {
            _isLoading.value = false
        }
    }

    suspend fun validAccessToken(): String? {
        val current = _session.value ?: return null
        val exp = current.expiresAtMillis
        if (exp != null && exp - System.currentTimeMillis() < 60_000L) {
            refreshSession()
        }
        return _session.value?.accessToken
    }

    suspend fun signIn(email: String, password: String): Boolean = withContext(Dispatchers.IO) {
        _errorMessage.value = null
        if (!isConfigured) {
            _errorMessage.value = "Supabase credentials missing in secrets.properties."
            return@withContext false
        }

        val cleanEmail = email.trim().lowercase()
        val body = """{"email":${json.encodeToString(cleanEmail)},"password":${json.encodeToString(password)}}"""
            .toRequestBody(jsonMediaType)

        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/auth/v1/token?grant_type=password")
            .post(body)
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .build()

        return@withContext try {
            client.newCall(req).execute().use { resp ->
                val respBody = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) {
                    _errorMessage.value = parseSupabaseError(respBody) ?: "Invalid email or password."
                    return@use false
                }
                val decoded = json.decodeFromString<SupabaseAuthResponse>(respBody)
                val stored = StoredSession(
                    accessToken = decoded.accessToken,
                    refreshToken = decoded.refreshToken,
                    userId = decoded.user.id,
                    email = decoded.user.email,
                    expiresAtMillis = decoded.expiresIn?.let { System.currentTimeMillis() + it * 1000L }
                )
                saveSession(stored)
                _session.value = stored
                fetchProfile()
                true
            }
        } catch (e: Exception) {
            _errorMessage.value = e.localizedMessage ?: "Network error"
            false
        }
    }

    suspend fun verifyInviteCode(rawCode: String): Boolean = withContext(Dispatchers.IO) {
        val code = rawCode.trim().uppercase()
        if (code.isEmpty()) return@withContext false
        if (masterInviteCodes.contains(code)) return@withContext true
        if (!isConfigured) return@withContext false

        val encoded = URLEncoder.encode(code, "UTF-8")
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/invites?code=eq.$encoded&select=code,is_active,uses_remaining,tier&limit=1")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer ${BuildConfig.SUPABASE_ANON_KEY}")
            .build()

        return@withContext try {
            client.newCall(req).execute().use { resp ->
                val rows = json.decodeFromString<List<InviteRow>>(resp.body?.string() ?: "[]")
                val row = rows.firstOrNull() ?: return@use false
                row.isActive == true && (row.usesRemaining == null || row.usesRemaining > 0)
            }
        } catch (_: Exception) {
            false
        }
    }

    suspend fun signUp(
        displayName: String,
        email: String,
        password: String,
        inviteCode: String
    ): Pair<Boolean, String> = withContext(Dispatchers.IO) {
        _errorMessage.value = null
        if (!verifyInviteCode(inviteCode)) {
            val msg = "Invalid or expired invitation code."
            _errorMessage.value = msg
            return@withContext false to msg
        }
        if (!isConfigured) return@withContext false to "Supabase configuration missing."

        val cleanEmail = email.trim().lowercase()
        val cleanName = displayName.trim().ifEmpty { cleanEmail.substringBefore("@").ifEmpty { "Listener" } }
        val payload = """
            {
              "email": ${json.encodeToString(cleanEmail)},
              "password": ${json.encodeToString(password)},
              "data": {
                "display_name": ${json.encodeToString(cleanName)},
                "invite_code": ${json.encodeToString(inviteCode.trim().uppercase())}
              }
            }
        """.trimIndent().toRequestBody(jsonMediaType)

        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/auth/v1/signup")
            .post(payload)
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .build()

        return@withContext try {
            client.newCall(req).execute().use { resp ->
                val respBody = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) {
                    val msg = parseSupabaseError(respBody) ?: "Could not create account."
                    _errorMessage.value = msg
                    return@use false to msg
                }

                val decoded = runCatching { json.decodeFromString<SupabaseAuthResponse>(respBody) }.getOrNull()
                if (decoded != null) {
                    val stored = StoredSession(
                        accessToken = decoded.accessToken,
                        refreshToken = decoded.refreshToken,
                        userId = decoded.user.id,
                        email = decoded.user.email,
                        expiresAtMillis = decoded.expiresIn?.let { System.currentTimeMillis() + it * 1000L }
                    )
                    saveSession(stored)
                    _session.value = stored
                    fetchProfile()
                    true to "Welcome to Velar!"
                } else {
                    true to "Account created! Check your inbox to confirm your email, then sign in."
                }
            }
        } catch (e: Exception) {
            val msg = e.localizedMessage ?: "Sign up failed"
            _errorMessage.value = msg
            false to msg
        }
    }

    suspend fun refreshSession() = withContext(Dispatchers.IO) {
        val current = _session.value ?: return@withContext
        if (!isConfigured) return@withContext

        val body = """{"refresh_token":${json.encodeToString(current.refreshToken)}}"""
            .toRequestBody(jsonMediaType)
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/auth/v1/token?grant_type=refresh_token")
            .post(body)
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .build()

        runCatching {
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return@use
                val decoded = json.decodeFromString<SupabaseAuthResponse>(resp.body?.string().orEmpty())
                val updated = StoredSession(
                    accessToken = decoded.accessToken,
                    refreshToken = decoded.refreshToken,
                    userId = decoded.user.id,
                    email = decoded.user.email,
                    expiresAtMillis = decoded.expiresIn?.let { System.currentTimeMillis() + it * 1000L }
                )
                saveSession(updated)
                _session.value = updated
            }
        }
    }

    suspend fun fetchProfile() = withContext(Dispatchers.IO) {
        val current = _session.value ?: return@withContext
        if (!isConfigured) return@withContext

        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/profiles?id=eq.${current.userId}&select=id,display_name,avatar_url,role&limit=1")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer ${current.accessToken}")
            .build()

        runCatching {
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return@use
                val list = json.decodeFromString<List<UserProfile>>(resp.body?.string() ?: "[]")
                _profile.value = list.firstOrNull() ?: UserProfile(
                    id = current.userId,
                    displayName = current.email?.substringBefore("@")
                )
            }
        }
    }

    suspend fun updateDisplayName(name: String): Boolean = withContext(Dispatchers.IO) {
        val uid = _session.value?.userId ?: return@withContext false
        val token = validAccessToken() ?: return@withContext false
        val clean = name.trim()
        if (clean.isEmpty()) return@withContext false

        val body = """{"display_name":${json.encodeToString(clean)}}""".toRequestBody(jsonMediaType)
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/profiles?id=eq.$uid")
            .patch(body)
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()

        return@withContext try {
            client.newCall(req).execute().use { resp ->
                if (resp.isSuccessful) {
                    _profile.value = _profile.value?.copy(displayName = clean)
                    true
                } else false
            }
        } catch (_: Exception) {
            false
        }
    }

    suspend fun signOut() = withContext(Dispatchers.IO) {
        val token = _session.value?.accessToken
        if (token != null && isConfigured) {
            val req = Request.Builder()
                .url("${BuildConfig.SUPABASE_URL}/auth/v1/logout")
                .post("{}".toRequestBody(jsonMediaType))
                .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
                .addHeader("Authorization", "Bearer $token")
                .build()
            runCatching { client.newCall(req).execute().close() }
        }
        prefs.edit().remove("session_json").apply()
        _session.value = null
        _profile.value = null
        _errorMessage.value = null
    }

    private fun saveSession(session: StoredSession) {
        prefs.edit().putString("session_json", json.encodeToString(session)).apply()
    }

    private fun parseSupabaseError(raw: String): String? {
        return runCatching {
            val obj = json.parseToJsonElement(raw).jsonObject
            obj["msg"]?.jsonPrimitive?.content
                ?: obj["error_description"]?.jsonPrimitive?.content
                ?: obj["message"]?.jsonPrimitive?.content
                ?: obj["error"]?.jsonPrimitive?.content
        }.getOrNull()
    }
}
