package org.onecore.plugin

import android.net.Uri
import android.os.ParcelFileDescriptor
import java.io.File
import java.io.FileNotFoundException

class BinaryProvider : NativePluginProvider() {

    override fun populateFiles(provider: PathProvider) {
        provider.addPath(PluginContract.ENTRY_PATH, 0b111101101)
        provider.addPath(PluginContract.EXECUTABLE_NAME, 0b111101101)
    }

    override fun getExecutable(): String {
        val context = requireNotNull(context) { "Context must not be null" }
        return File(context.applicationInfo.nativeLibraryDir, PluginContract.EXECUTABLE_NAME).absolutePath
    }

    override fun openFile(uri: Uri): ParcelFileDescriptor {
        val target = uri.path?.trim('/') ?: ""
        if (target == PluginContract.ENTRY_PATH || target == PluginContract.EXECUTABLE_NAME) {
            val file = File(getExecutable())
            if (file.exists()) {
                return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
            }
        }
        throw FileNotFoundException("Native binary not found for URI: $uri")
    }
}
