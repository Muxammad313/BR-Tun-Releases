package net.brovpn.brovpn

import android.content.Context
import android.app.ActivityManager
import android.os.SystemClock
import android.os.Build
import org.json.JSONObject
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "brtun.android/diagnostics")
            .setMethodCallHandler { call, result ->
                if (call.method != "vpnDiagnostics") {
                    result.notImplemented()
                } else {
                    val executable = File(applicationInfo.nativeLibraryDir, "libtun2socks.so")
                    val manager = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                    val capabilities = manager.getNetworkCapabilities(manager.activeNetwork)
                    var established = false
                    var relayReady = false
                    var coreRunning = false
                    var error = ""
                    try {
                        val state = JSONObject(File(filesDir, "brtun-vpn-state.json").readText())
                        val processes = (getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).runningAppProcesses
                        val alive = processes?.any { it.pid == state.optInt("pid") && it.uid == applicationInfo.uid } == true
                        val age = SystemClock.elapsedRealtime() - state.optLong("updated")
                        if (alive && age >= 0 && age < 3000) {
                            established = state.optBoolean("established")
                            relayReady = state.optBoolean("relayReady")
                            coreRunning = state.optBoolean("coreRunning")
                            error = state.optString("error")
                        }
                    } catch (_: Exception) { }
                    val ownNetworkVisible = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        manager.allNetworks.any { network ->
                            val info = manager.getNetworkCapabilities(network)
                            info?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true && info.ownerUid == applicationInfo.uid
                        }
                    } else {
                        established && capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
                    }
                    result.success(mapOf(
                        "tunnelExecutable" to (executable.exists() && executable.canExecute()),
                        "vpnActive" to established,
                        "serviceRunning" to ((getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).getRunningServices(100).any { it.service.className.endsWith(".V2rayVPNService") }),
                        "relayReady" to relayReady,
                        "coreRunning" to coreRunning,
                        "error" to error,
                        "ownNetworkVisible" to ownNetworkVisible,
                        "networkVisible" to (capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true)
                    ))
                }
            }
    }
}
