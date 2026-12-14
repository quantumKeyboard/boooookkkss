package dev.quantumkeyboard.boooookkkss

import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import java.io.File

/**
 * Copies the supported book files of a Storage Access Framework tree into an app-private directory, keeping
 * the folder layout, so the indexer and the reader work on stable paths (docs/modules/library.md). Files
 * whose size and modified time match are not copied again; mirror files that left the tree are deleted.
 * Blocking: call it off the main thread.
 */
class SafMirror(private val context: Context) {
    data class Result(val copied: Int, val skipped: Int, val removed: Int)

    private val resolver: ContentResolver get() = context.contentResolver

    fun sync(treeUri: Uri, destDir: File): Result {
        destDir.mkdirs()
        val seen = HashSet<String>()
        var copied = 0
        var skipped = 0
        val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
        fun walk(docId: String, rel: String) {
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, docId)
            val cols = arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_MIME_TYPE,
                DocumentsContract.Document.COLUMN_SIZE,
                DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            )
            val entries = ArrayList<Array<Any?>>()
            resolver.query(children, cols, null, null, null)?.use { c ->
                while (c.moveToNext()) {
                    entries.add(arrayOf(c.getString(0), c.getString(1), c.getString(2), c.getLong(3), c.getLong(4)))
                }
            }
            for (e in entries) {
                val id = e[0] as String
                val name = (e[1] as String?) ?: continue
                val mime = e[2] as String?
                val size = e[3] as Long
                val modified = e[4] as Long
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    if (name.startsWith(".") || name.startsWith("$")) continue
                    walk(id, if (rel.isEmpty()) name else "$rel/$name")
                } else if (isSupported(name)) {
                    val relPath = if (rel.isEmpty()) name else "$rel/$name"
                    seen.add(relPath)
                    val target = File(destDir, relPath)
                    if (target.isFile && target.length() == size && target.lastModified() == modified) {
                        skipped++
                    } else {
                        copyOne(DocumentsContract.buildDocumentUriUsingTree(treeUri, id), target, modified)
                        copied++
                    }
                }
            }
        }
        walk(rootDocId, "")
        val removed = prune(destDir, destDir, seen)
        return Result(copied, skipped, removed)
    }

    private fun copyOne(source: Uri, target: File, modified: Long) {
        target.parentFile?.mkdirs()
        val tmp = File(target.path + ".tmp")
        resolver.openInputStream(source)?.use { input ->
            tmp.outputStream().use { out -> input.copyTo(out, 256 * 1024) }
        } ?: throw java.io.IOException("cannot open $source")
        if (modified > 0) tmp.setLastModified(modified)
        if (target.exists()) target.delete()
        if (!tmp.renameTo(target)) throw java.io.IOException("cannot move ${tmp.path}")
    }

    /** Deletes mirror files that are not in [seen] (and stray .tmp files), then empty folders. */
    private fun prune(root: File, dir: File, seen: Set<String>): Int {
        var removed = 0
        for (f in dir.listFiles() ?: return 0) {
            if (f.isDirectory) {
                removed += prune(root, f, seen)
                if (f.listFiles()?.isEmpty() == true) f.delete()
            } else {
                val rel = f.relativeTo(root).path.replace(File.separatorChar, '/')
                if (rel !in seen) {
                    f.delete()
                    removed++
                }
            }
        }
        return removed
    }

    companion object {
        private val extensions = setOf("epub", "pdf", "mobi", "fb2", "xps", "cbz")

        fun isSupported(name: String): Boolean {
            val dot = name.lastIndexOf('.')
            return dot > 0 && name.substring(dot + 1).lowercase() in extensions
        }
    }
}
