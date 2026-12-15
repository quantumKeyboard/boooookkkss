package dev.quantumkeyboard.boooookkkss

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import java.io.FileNotFoundException
import java.io.IOException

/**
 * The notes folder inside a Storage Access Framework tree with a persisted read+write grant (an Obsidian vault in
 * Documents, say). Every call names a folder by its path below the tree (`["Books"]`; empty is the tree itself).
 * Blocking: call it off the main thread.
 */
class SafExport(private val context: Context) {
    private val resolver get() = context.contentResolver

    private class Child(val docId: String, val name: String, val isDir: Boolean)

    /** Creates `name` in the folder at [path], or replaces its content when it exists. Folders on the way are made. */
    fun write(treeUri: Uri, path: List<String>, name: String, content: String) {
        val dir = resolveDir(treeUri, path, create = true)!!
        val existing = children(treeUri, dir).firstOrNull { !it.isDir && it.name == name }
        val doc = if (existing != null) {
            DocumentsContract.buildDocumentUriUsingTree(treeUri, existing.docId)
        } else {
            DocumentsContract.createDocument(
                resolver,
                DocumentsContract.buildDocumentUriUsingTree(treeUri, dir),
                // octet-stream: providers keep the display name as given (a text/* type could add ".txt").
                "application/octet-stream",
                name,
            ) ?: throw IOException("cannot create $name")
        }
        // "wt": truncate, then write the whole file.
        resolver.openOutputStream(doc, "wt")?.use { out ->
            out.write(content.toByteArray(Charsets.UTF_8))
        } ?: throw IOException("cannot open $name")
    }

    /** Makes the folder [name] inside the folder at [parent] when it is not there yet (and the folders above it). */
    fun mkdir(treeUri: Uri, parent: List<String>, name: String) {
        resolveDir(treeUri, parent + name, create = true)
    }

    /** The names of the files (not folders) in the folder at [path]; empty when the folder does not exist. */
    fun list(treeUri: Uri, path: List<String>): List<String> {
        val dir = resolveDir(treeUri, path, create = false) ?: return emptyList()
        return children(treeUri, dir).filter { !it.isDir }.map { it.name }
    }

    /** The text of [name], or null when there is no such file. */
    fun read(treeUri: Uri, path: List<String>, name: String): String? {
        val dir = resolveDir(treeUri, path, create = false) ?: return null
        val file = children(treeUri, dir).firstOrNull { !it.isDir && it.name == name } ?: return null
        val uri = DocumentsContract.buildDocumentUriUsingTree(treeUri, file.docId)
        return resolver.openInputStream(uri)?.use { it.readBytes().toString(Charsets.UTF_8) }
            ?: throw FileNotFoundException(name)
    }

    /** Deletes [name]; nothing happens when there is no such file. */
    fun delete(treeUri: Uri, path: List<String>, name: String) {
        val dir = resolveDir(treeUri, path, create = false) ?: return
        val file = children(treeUri, dir).firstOrNull { !it.isDir && it.name == name } ?: return
        DocumentsContract.deleteDocument(resolver, DocumentsContract.buildDocumentUriUsingTree(treeUri, file.docId))
    }

    /** The document id of the folder at [path] below the tree; null when it is missing and [create] is false. */
    private fun resolveDir(treeUri: Uri, path: List<String>, create: Boolean): String? {
        var id = DocumentsContract.getTreeDocumentId(treeUri)
        for (segment in path) {
            val found = children(treeUri, id).firstOrNull { it.isDir && it.name == segment }
            id = if (found != null) {
                found.docId
            } else {
                if (!create) return null
                val made = DocumentsContract.createDocument(
                    resolver,
                    DocumentsContract.buildDocumentUriUsingTree(treeUri, id),
                    DocumentsContract.Document.MIME_TYPE_DIR,
                    segment,
                ) ?: throw IOException("cannot create folder $segment")
                DocumentsContract.getDocumentId(made)
            }
        }
        return id
    }

    private fun children(treeUri: Uri, parentId: String): List<Child> {
        val uri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentId)
        val cols = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        val out = ArrayList<Child>()
        resolver.query(uri, cols, null, null, null)?.use { c ->
            while (c.moveToNext()) {
                val name = c.getString(1) ?: continue
                out.add(Child(c.getString(0), name, c.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR))
            }
        }
        return out
    }
}
