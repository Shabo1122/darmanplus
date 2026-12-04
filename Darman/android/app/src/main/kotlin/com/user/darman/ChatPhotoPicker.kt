package com.user.darman

import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.ext.SdkExtensions
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.webkit.MimeTypeMap
import android.widget.FrameLayout
import android.widget.photopicker.EmbeddedPhotoPickerClient
import android.widget.photopicker.EmbeddedPhotoPickerFeatureInfo
import android.widget.photopicker.EmbeddedPhotoPickerProviderFactory
import android.widget.photopicker.EmbeddedPhotoPickerSession
import androidx.annotation.RequiresExtension
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

internal object ChatPhotoPicker {
    const val CHANNEL = "com.user.darman/chat_photo_picker"
    private const val SERVICE = "com.android.photopicker.core.embedded.EmbeddedService.BIND"

    fun register(context: Context, engine: FlutterEngine) {
        val messenger = engine.dartExecutor.binaryMessenger
        val available = Build.VERSION.SDK_INT >= 34 &&
            SdkExtensions.getExtensionVersion(34) >= 15 &&
            context.packageManager.queryIntentServices(Intent(SERVICE), 0).isNotEmpty()

        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "isAvailable") result.success(available)
            else result.notImplemented()
        }
        if (available) {
            engine.platformViewsController.registry.registerViewFactory(
                CHANNEL,
                object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
                    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
                        EmbeddedChatPhotoPicker(context, messenger, viewId, args as Map<*, *>)
                },
            )
        }
    }
}

@RequiresExtension(extension = 34, version = 15)
private class EmbeddedChatPhotoPicker(
    private val context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    args: Map<*, *>,
) : PlatformView, SurfaceHolder.Callback, EmbeddedPhotoPickerClient {
    private companion object {
        val photoCopies = Executors.newSingleThreadExecutor()
        const val OPEN_TIMEOUT_MS = 5000L
        const val MAX_CHAT_IMAGE_BYTES = 15L * 1024 * 1024
    }

    private val channel = MethodChannel(messenger, "${ChatPhotoPicker.CHANNEL}/$viewId")
    private val selected = linkedSetOf<Uri>()
    private var session: EmbeddedPhotoPickerSession? = null
    private var opening = false
    private var disposed = false
    private var failed = false
    private var copying = false
    private var expanded = args["expanded"] == true
    private val openTimeout = Runnable { if (opening) fail() }
    private val features = EmbeddedPhotoPickerFeatureInfo.Builder()
        .setMimeTypes(listOf("image/*"))
        .setAccentColor((args["accent"] as Number).toLong())
        .setMaxSelectionLimit((args["limit"] as Number).toInt())
        .setOrderedSelection(true)
        .build()
    private val surface = SurfaceView(context).apply {
        // The system renders and handles input in its own process.
        setZOrderOnTop(true)
        holder.addCallback(this@EmbeddedChatPhotoPicker)
    }
    private val container = object : FrameLayout(context) {
        override fun onConfigurationChanged(config: Configuration) {
            super.onConfigurationChanged(config)
            session?.notifyConfigurationChanged(config)
        }

        override fun onWindowVisibilityChanged(visibility: Int) {
            super.onWindowVisibilityChanged(visibility)
            session?.notifyVisibilityChanged(visibility == VISIBLE)
        }
    }.apply {
        addView(surface, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setExpanded" -> {
                    expanded = call.arguments == true
                    session?.notifyPhotoPickerExpanded(expanded)
                    result.success(null)
                }
                "previewSelection" -> {
                    copySelection()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun getView() = container

    override fun surfaceCreated(holder: SurfaceHolder) = Unit

    @Suppress("DEPRECATION") // openSession's public API takes a SurfaceView host IBinder.
    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        if (disposed || failed || width <= 0 || height <= 0) return
        session?.let {
            it.notifyResized(width, height)
            return
        }
        if (opening) return
        val hostToken = surface.hostToken
        val display = surface.display
        if (hostToken == null || display == null) {
            fail()
            return
        }
        opening = true
        surface.postDelayed(openTimeout, OPEN_TIMEOUT_MS)
        try {
            EmbeddedPhotoPickerProviderFactory.create(context).openSession(
                hostToken, display.displayId, width, height, features, context.mainExecutor, this,
            )
        } catch (_: RuntimeException) {
            fail()
        } catch (_: LinkageError) {
            fail()
        }
    }

    override fun surfaceDestroyed(holder: SurfaceHolder) {
        // A detached surface cannot be reused by an in-flight session.
        if (opening) {
            fail()
        } else {
            closeSession()
        }
    }

    override fun onSessionOpened(session: EmbeddedPhotoPickerSession) {
        surface.removeCallbacks(openTimeout)
        opening = false
        if (disposed || failed || !surface.holder.surface.isValid) {
            session.close()
            if (!disposed && !failed) fail()
            return
        }
        this.session = session
        surface.setChildSurfacePackage(session.surfacePackage)
        session.notifyResized(surface.width, surface.height)
        session.notifyPhotoPickerExpanded(expanded)
        channel.invokeMethod("selectionCount", selected.size)
        channel.invokeMethod("ready", null)
    }

    override fun onSessionError(cause: Throwable) = fail()

    override fun onUriPermissionGranted(uris: List<Uri>) {
        selected.addAll(uris)
        channel.invokeMethod("selectionCount", selected.size)
    }

    override fun onUriPermissionRevoked(uris: List<Uri>) {
        selected.removeAll(uris.toSet())
        channel.invokeMethod("selectionCount", selected.size)
    }

    override fun onSelectionComplete() = copySelection()

    private fun copySelection() {
        if (disposed || failed || copying || selected.isEmpty()) return
        val uris = selected.toList()
        copying = true
        photoCopies.execute {
            val files = mutableListOf<Map<String, String>>()
            val failure = runCatching {
                uris.forEach { files.add(copyPhoto(it)) }
            }.exceptionOrNull()
            context.mainExecutor.execute {
                copying = false
                if (failure != null || disposed || failed) {
                    files.forEach { File(it.getValue("path")).delete() }
                    if (!disposed && !failed) {
                        channel.invokeMethod("copyFailed", failure is PhotoTooLarge)
                    }
                } else {
                    channel.invokeMethod("selected", files)
                }
            }
        }
    }

    private fun copyPhoto(uri: Uri): Map<String, String> {
        val resolver = context.contentResolver
        val mime = resolver.getType(uri)?.takeIf { it.startsWith("image/") }
            ?: throw IOException("Expected a selected image")
        val extension = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: "img"
        val file = File.createTempFile("chat-photo-", ".$extension", context.cacheDir)
        try {
            val input = resolver.openInputStream(uri) ?: throw IOException("Image unavailable")
            input.use { stream ->
                file.outputStream().use { output ->
                    val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                    var size = 0L
                    while (true) {
                        val count = stream.read(buffer)
                        if (count == -1) break
                        size += count
                        if (size > MAX_CHAT_IMAGE_BYTES) throw PhotoTooLarge()
                        output.write(buffer, 0, count)
                    }
                }
            }
            return mapOf("path" to file.path, "mimeType" to mime)
        } catch (error: Exception) {
            file.delete()
            throw error
        }
    }

    private fun fail() {
        if (disposed || failed) return
        failed = true
        closeSession()
        channel.invokeMethod("unavailable", null)
    }

    private fun closeSession() {
        surface.removeCallbacks(openTimeout)
        opening = false
        session?.close()
        session = null
        selected.clear()
    }

    override fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        surface.holder.removeCallback(this)
        closeSession()
    }
}

private class PhotoTooLarge : IOException()
