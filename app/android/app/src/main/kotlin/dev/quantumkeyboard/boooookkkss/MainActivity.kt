package dev.quantumkeyboard.boooookkkss

import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Hosts the `boooookkkss/saf` channel: pick a folder with the Storage Access Framework (persisted read grant),
 * mirror it into app storage, release the grant. Everything slow runs on a background thread.
 */
class MainActivity : FlutterActivity() {
    private val pool = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boooookkkss/saf")
            .setMethodCallHandler(::onCall)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickTree" -> {
                if (pending != null) {
                    result.error("busy", "A folder picker is already open", null)
                    return
                }
                pending = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PREFIX_URI_PERMISSION,
                )
                startActivityForResult(intent, PICK_TREE)
            }
            "sync" -> {
                val uri = Uri.parse(call.argument<String>("uri"))
                val dest = File(call.argument<String>("dest")!!)
                pool.execute {
                    try {
                        val r = SafMirror(this).sync(uri, dest)
                        runOnUiThread {
                            result.success(mapOf("copied" to r.copied, "skipped" to r.skipped, "removed" to r.removed))
                        }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("sync", e.message, null) }
                    }
                }
            }
            "hasGrant" -> {
                val uri = call.argument<String>("uri")
                val has = contentResolver.persistedUriPermissions.any { it.uri.toString() == uri && it.isReadPermission }
                result.success(has)
            }
            "release" -> {
                val uri = Uri.parse(call.argument<String>("uri"))
                try {
                    contentResolver.releasePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                } catch (_: SecurityException) {
                    // already gone
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_TREE) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending
        pending = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result?.success(null)
            return
        }
        contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        val docUri = DocumentsContract.buildDocumentUriUsingTree(uri, DocumentsContract.getTreeDocumentId(uri))
        var name: String? = null
        contentResolver.query(
            docUri, arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null,
        )?.use { c -> if (c.moveToFirst()) name = c.getString(0) }
        result?.success(mapOf("uri" to uri.toString(), "name" to (name ?: "Books")))
    }

    override fun onDestroy() {
        pool.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val PICK_TREE = 4711
    }
}
