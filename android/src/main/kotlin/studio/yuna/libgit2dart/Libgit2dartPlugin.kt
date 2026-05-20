package studio.yuna.libgit2dart

import io.flutter.embedding.engine.plugins.FlutterPlugin

/**
 * Stub plugin entry. libgit2dart on Android works entirely through Dart
 * FFI ([DynamicLibrary.open] resolving libgit2-1.5.0.so out of the host
 * app's native lib dir), so the Flutter side does not need to dispatch
 * any method channels. The class exists only so the host app's
 * GeneratedPluginRegistrant has something to construct.
 */
class Libgit2dartPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // No-op: native library is loaded lazily from Dart via FFI.
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // No-op.
    }
}
