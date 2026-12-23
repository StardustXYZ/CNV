package it.stardustxyz.cnv

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** The app's screen. It also keeps the launcher icon in the colour of the theme. */
class CnvActivity : FlutterActivity() {
    // Theme id -> launcher entry of AndroidManifest.xml
    private val icons = mapOf(
        "sipario" to "MainActivity",
        "viola" to "IconaViola",
        "notte" to "IconaNotte",
        "neon" to "IconaNeon",
        "smeraldo" to "IconaSmeraldo",
        "ghiaccio" to "IconaGhiaccio",
        "ottone" to "IconaOttone",
        "pellicola" to "IconaPellicola",
    )
    private var wanted: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cnv/icona").setMethodCallHandler { call, result ->
            if (call.method == "usa") {
                wanted = call.arguments as? String
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    // Only in the background: with the app open some launchers would close it
    override fun onStop() {
        super.onStop()
        val chosen = icons[wanted] ?: return
        turn(chosen, true) // first on, then the others off: there is always an icon
        for (name in icons.values) if (name != chosen) turn(name, false)
    }

    private fun turn(name: String, on: Boolean) {
        val entry = ComponentName(this, "it.stardustxyz.cnv.$name")
        val state =
            if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        val now = packageManager.getComponentEnabledSetting(entry)
        val isOn = now == PackageManager.COMPONENT_ENABLED_STATE_ENABLED ||
            (now == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT && name == "MainActivity")
        if (isOn != on) packageManager.setComponentEnabledSetting(entry, state, PackageManager.DONT_KILL_APP)
    }
}
