package com.ayahlock.lock_wallpaper

import android.app.WallpaperManager
import android.content.ContentValues
import android.provider.MediaStore
import java.io.File
import android.content.Context
import android.graphics.BitmapFactory
import android.location.Geocoder
import java.util.Locale
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.DisplayMetrics
import android.view.Display
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class LockWallpaperPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "lock_wallpaper")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "screenSize" -> {
                val dm = DisplayMetrics()
                val display = (context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager)
                    .getDisplay(Display.DEFAULT_DISPLAY)
                @Suppress("DEPRECATION")
                display.getRealMetrics(dm)
                result.success(mapOf("width" to dm.widthPixels, "height" to dm.heightPixels))
            }
            "setWallpaper" -> {
                val path = call.argument<String>("path")
                val target = call.argument<String>("target") ?: "lock"
                if (path == null) {
                    result.error("ARGS", "Missing image path", null)
                    return
                }
                // Decoding and setting a wallpaper is slow, so do it off the main thread.
                Thread {
                    try {
                        val bitmap = BitmapFactory.decodeFile(path)
                            ?: throw IllegalStateException("Could not read the wallpaper image")
                        val wm = WallpaperManager.getInstance(context)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            val flags = when (target) {
                                "home" -> WallpaperManager.FLAG_SYSTEM
                                "both" -> WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
                                else -> WallpaperManager.FLAG_LOCK
                            }
                            wm.setBitmap(bitmap, null, true, flags)
                        } else {
                            wm.setBitmap(bitmap)
                        }
                        bitmap.recycle()
                        main.post { result.success(true) }
                    } catch (e: Exception) {
                        main.post { result.error("WALLPAPER", e.message, null) }
                    }
                }.start()
            }
            "placeName" -> {
                val lat = call.argument<Double>("lat")
                val lng = call.argument<Double>("lng")
                if (lat == null || lng == null || !Geocoder.isPresent()) {
                    result.success(null)
                    return
                }
                // Looking up a place name uses the network, so do it off the main thread.
                Thread {
                    val name = try {
                        @Suppress("DEPRECATION")
                        val a = Geocoder(context, Locale.getDefault()).getFromLocation(lat, lng, 1)?.firstOrNull()
                        if (a == null) null else listOf(a.subLocality, a.locality, a.subAdminArea, a.adminArea)
                            .mapNotNull { it?.trim() }
                            .filter { it.isNotEmpty() }
                            .distinct()
                            .take(2)
                            .joinToString(", ")
                            .ifEmpty { null }
                    } catch (e: Exception) {
                        null
                    }
                    main.post { result.success(name) }
                }.start()
            }
            "saveImage" -> {
                // Saves a PNG into Pictures/Ayahlock. Android 10+ needs no permission for this;
                // older phones return false and the app suggests Share instead.
                val path = call.argument<String>("path")
                val name = call.argument<String>("name") ?: "verse.png"
                if (path == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                    result.success(false)
                    return
                }
                Thread {
                    try {
                        val resolver = context.contentResolver
                        val values = ContentValues().apply {
                            put(MediaStore.Images.Media.DISPLAY_NAME, name)
                            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Ayahlock")
                            put(MediaStore.Images.Media.IS_PENDING, 1)
                        }
                        val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                            ?: throw IllegalStateException("Could not create the image")
                        resolver.openOutputStream(uri)?.use { out -> File(path).inputStream().use { it.copyTo(out) } }
                        values.clear()
                        values.put(MediaStore.Images.Media.IS_PENDING, 0)
                        resolver.update(uri, values, null, null)
                        main.post { result.success(true) }
                    } catch (e: Exception) {
                        main.post { result.error("SAVE", e.message, null) }
                    }
                }.start()
            }
            else -> result.notImplemented()
        }
    }
}
