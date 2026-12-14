package dev.quantumkeyboard.boooookkkss

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract

/**
 * Writes Markdown exports into a Storage Access Framework tree with a persisted write grant (an Obsidian vault in
 * Documents, say): creates `name` at the top of the tree, or replaces its content when it exists.
 * Blocking: call it off the main thread.
 */
class SafExport(private val context: Context) {
    fun write(treeUri: Uri, name: String, content: String) {
        val resolver = context.contentResolver
        val rootId = DocumentsContract.getTreeDocumentId(treeUri)
        val existing = find(treeUri, rootId, name)
        val doc = existing ?: DocumentsContract.createDocument(
            resolver,
            DocumentsContract.buildDocumentUriUsingTree(treeUri, rootId),
            // octet-stream: providers keep the display name as given (a text/* type could add ".txt").
            "application/octet-stream",
            name,
        ) ?: throw java.io.IOException("cannot create $name")
        // "wt": truncate, then write the whole file.
        resolver.openOutputStream(doc, "wt")?.use { out ->
            out.write(content.toByteArray(Charsets.UTF_8))
        } ?: throw java.io.IOException("cannot open $name")
    }

    private fun find(treeUri: Uri, parentId: String, name: String): Uri? {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentId)
        val cols = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
        )
        context.contentResolver.query(children, cols, null, null, null)?.use { c ->
            while (c.moveToNext()) {
                if (c.getString(1) == name) return DocumentsContract.buildDocumentUriUsingTree(treeUri, c.getString(0))
            }
        }
        return null
    }
}
