package org.onecore.plugin

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.Bundle
import android.os.ParcelFileDescriptor

abstract class NativePluginProvider : ContentProvider() {
    override fun getType(uri: Uri): String = "application/x-elf"

    override fun onCreate(): Boolean = true

    protected abstract fun populateFiles(provider: PathProvider)

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor {
        check(selection == null && selectionArgs == null && sortOrder == null)
        val result = MatrixCursor(projection ?: arrayOf(PluginContract.COLUMN_PATH, PluginContract.COLUMN_MODE))
        populateFiles(PathProvider(uri, result))
        return result
    }

    open fun getExecutable(): String = throw UnsupportedOperationException()

    abstract fun openFile(uri: Uri): ParcelFileDescriptor

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        check(mode == "r")
        return openFile(uri)
    }

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle? {
        return when (method) {
            PluginContract.METHOD_GET_EXECUTABLE -> {
                Bundle().apply {
                    putString(PluginContract.EXTRA_ENTRY, getExecutable())
                }
            }
            else -> super.call(method, arg, extras)
        }
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? =
        throw UnsupportedOperationException()

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = throw UnsupportedOperationException()

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int =
        throw UnsupportedOperationException()
}
