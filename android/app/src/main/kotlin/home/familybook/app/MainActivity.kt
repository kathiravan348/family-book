package home.familybook.app

import android.accounts.Account
import android.app.Activity
import android.content.Intent
import android.net.Uri
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.AuthorizationResult
import com.google.android.gms.auth.api.identity.ClearTokenRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Scope
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Asks Google Play services for permission to use the family's two sheets.
 *
 * For the sheets it asks only for "drive.file": files it made itself, or files
 * the person picked. It can never see anything else in anyone's Google Drive.
 *
 * Someone who turns on the entries from Gemini is also asked for
 * "tasks.readonly": the app may look at their Google Tasks, never change them.
 */
class MainActivity : FlutterFragmentActivity() {
    private var waiting: MethodChannel.Result? = null

    private val askPerson =
        registerForActivityResult(ActivityResultContracts.StartIntentSenderForResult()) { r ->
            val reply = waiting ?: return@registerForActivityResult
            waiting = null
            if (r.resultCode != Activity.RESULT_OK && r.data == null) {
                reply.error("cancelled", "Closed before it was finished", null)
                return@registerForActivityResult
            }
            try {
                val result = Identity.getAuthorizationClient(this)
                    .getAuthorizationResultFromIntent(r.data)
                reply.success(describe(result))
            } catch (e: ApiException) {
                fail(reply, e)
            }
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "family_book/google")
            .setMethodCallHandler { call, reply ->
                when (call.method) {
                    "authorize" -> authorize(call, reply)
                    "clearToken" -> clearToken(call, reply)
                    "open" -> open(call, reply)
                    else -> reply.notImplemented()
                }
            }
    }

    private fun authorize(call: MethodCall, reply: MethodChannel.Result) {
        val mayAsk = call.argument<Boolean>("mayAsk") ?: false
        val pick = call.argument<Boolean>("pick") ?: false
        val tasks = call.argument<Boolean>("tasks") ?: false
        val email = call.argument<String>("email")

        val request = AuthorizationRequest.builder()
            .setRequestedScopes(listOf(Scope(if (tasks) TASKS_READONLY else DRIVE_FILE)))
        if (email != null) request.setAccount(Account(email, "com.google"))
        if (pick) {
            request.setOptOutIncludingGrantedScopes(true)
            request.setPrompt(AuthorizationRequest.Prompt.CONSENT)
            val p = AuthorizationRequest.ResourceParameter.PICKER_OAUTH_TRIGGER
            request.addResourceParameter(p, "true")
            request.addResourceParameter(
                AuthorizationRequest.ResourceParameter.PICKER_ALLOW_MULTIPLE, "true")
            request.addResourceParameter(
                AuthorizationRequest.ResourceParameter.PICKER_MIMETYPES,
                "application/vnd.google-apps.spreadsheet")
        } else if (email == null) {
            request.setPrompt(AuthorizationRequest.Prompt.SELECT_ACCOUNT)
        }

        Identity.getAuthorizationClient(this).authorize(request.build())
            .addOnSuccessListener { result ->
                val ask = result.pendingIntent
                when {
                    !result.hasResolution() || ask == null -> reply.success(describe(result))
                    !mayAsk -> reply.error("needs_person", "Google needs the person to agree", null)
                    waiting != null -> reply.error("busy", "Google is already asking", null)
                    else -> {
                        waiting = reply
                        askPerson.launch(IntentSenderRequest.Builder(ask.intentSender).build())
                    }
                }
            }
            .addOnFailureListener { e -> fail(reply, e) }
    }

    private fun describe(result: AuthorizationResult): Map<String, Any?> = mapOf(
        "token" to result.accessToken,
        "picked" to (result.tokenResponseParams?.getString("picked_file_ids") ?: "")
            .split(",").map { it.trim() }.filter { it.isNotEmpty() },
    )

    private fun fail(reply: MethodChannel.Result, e: Exception) {
        val code = (e as? ApiException)?.statusCode
        when (code) {
            CommonStatusCodes.CANCELED -> reply.error("cancelled", "Closed before it was finished", null)
            CommonStatusCodes.NETWORK_ERROR -> reply.error("offline", "No internet", null)
            CommonStatusCodes.DEVELOPER_ERROR ->
                reply.error("setup", "Google does not know this app yet", null)
            else -> reply.error("google", "Google code ${code ?: "unknown"}: ${e.message}", null)
        }
    }

    private fun clearToken(call: MethodCall, reply: MethodChannel.Result) {
        val token = call.argument<String>("token")
        if (token.isNullOrEmpty()) return reply.success(null)
        Identity.getAuthorizationClient(this)
            .clearToken(ClearTokenRequest.builder().setToken(token).build())
            .addOnCompleteListener { reply.success(null) }
    }

    /** Opens one of the family's own Google Sheets in the browser or Sheets app. */
    private fun open(call: MethodCall, reply: MethodChannel.Result) {
        val id = call.argument<String>("sheet") ?: ""
        if (!Regex("[A-Za-z0-9_-]{10,}").matches(id)) return reply.success(false)
        val ok = runCatching {
            startActivity(Intent(Intent.ACTION_VIEW,
                Uri.parse("https://docs.google.com/spreadsheets/d/$id/edit")))
        }.isSuccess
        reply.success(ok)
    }

    private companion object {
        const val DRIVE_FILE = "https://www.googleapis.com/auth/drive.file"
        const val TASKS_READONLY = "https://www.googleapis.com/auth/tasks.readonly"
    }
}
