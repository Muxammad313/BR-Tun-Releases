package com.github.blueboytm.flutter_v2ray.v2ray.services;

import android.app.Service;
import android.content.Intent;
import android.net.LocalSocket;
import android.net.LocalSocketAddress;
import android.net.VpnService;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.os.ParcelFileDescriptor;
import android.util.Log;

import com.github.blueboytm.flutter_v2ray.v2ray.core.V2rayCoreManager;
import com.github.blueboytm.flutter_v2ray.v2ray.interfaces.V2rayServicesListener;
import com.github.blueboytm.flutter_v2ray.v2ray.utils.AppConfigs;
import com.github.blueboytm.flutter_v2ray.v2ray.utils.V2rayConfig;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.FileDescriptor;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.Arrays;

public class V2rayVPNService extends VpnService implements V2rayServicesListener {
    private volatile ParcelFileDescriptor mInterface;
    private volatile Process process;
    private V2rayConfig v2rayConfig;
    private volatile boolean isRunning = false;
    private volatile boolean descriptorSent = false;
    private volatile boolean stopping = false;
    private final java.util.concurrent.atomic.AtomicBoolean stopRequested = new java.util.concurrent.atomic.AtomicBoolean(false);
    private int relayRestarts = 0;
    private final Handler heartbeat = new Handler(Looper.getMainLooper());
    private String diagnosticError = "";
    private final Runnable diagnostics = new Runnable() {
        @Override public void run() { writeDiagnostics(); if (!stopping) heartbeat.postDelayed(this, 400); }
    };
    private boolean relayAlive() {
        if (process == null) return false;
        try { process.exitValue(); return false; } catch (IllegalThreadStateException running) { return true; }
    }
    private synchronized void writeDiagnostics() {
        try {
            JSONObject state = new JSONObject();
            state.put("pid", android.os.Process.myPid());
            state.put("updated", SystemClock.elapsedRealtime());
            state.put("established", mInterface != null && mInterface.getFileDescriptor().valid());
            state.put("relayReady", descriptorSent && process != null && relayAlive());
            state.put("coreRunning", V2rayCoreManager.getInstance().isV2rayCoreRunning());
            state.put("error", diagnosticError);
            File temporary = new File(getFilesDir(), "brtun-vpn-state.tmp");
            try (java.io.FileOutputStream output = new java.io.FileOutputStream(temporary)) {
                output.write(state.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8));
            }
            temporary.renameTo(new File(getFilesDir(), "brtun-vpn-state.json"));
        } catch (Exception ignored) { }
    }

    @Override
    public void onCreate() {
        super.onCreate();
        V2rayCoreManager.getInstance().setUpListener(this);
        heartbeat.post(diagnostics);
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent == null) { stopAllProcess(); return START_NOT_STICKY; }
        AppConfigs.V2RAY_SERVICE_COMMANDS startCommand = (AppConfigs.V2RAY_SERVICE_COMMANDS) intent.getSerializableExtra("COMMAND");
        if (startCommand.equals(AppConfigs.V2RAY_SERVICE_COMMANDS.START_SERVICE)) {
            v2rayConfig = (V2rayConfig) intent.getSerializableExtra("V2RAY_CONFIG");
            if (v2rayConfig == null) {
                stopAllProcess(); return START_NOT_STICKY;
            }
            if (V2rayCoreManager.getInstance().isV2rayCoreRunning()) {
                V2rayCoreManager.getInstance().stopCore();
            }
            // Start the SOCKS listener before routing device traffic into it.
            // Otherwise early DNS requests enter a tunnel with no working core.
            if (V2rayCoreManager.getInstance().startCore(v2rayConfig)) {
                if (!setup()) { stopAllProcess(); return START_NOT_STICKY; }
                Log.e(V2rayProxyOnlyService.class.getSimpleName(), "onStartCommand success => v2ray core started.");
            } else {
                diagnosticError = "proxy_core_start_failed";
                stopAllProcess();
            }
        } else if (startCommand.equals(AppConfigs.V2RAY_SERVICE_COMMANDS.STOP_SERVICE)) {
            stopAllProcess();
            AppConfigs.V2RAY_CONFIG = null;
        } else if (startCommand.equals(AppConfigs.V2RAY_SERVICE_COMMANDS.MEASURE_DELAY)) {
            new Thread(() -> {
                Intent sendB = new Intent("CONNECTED_V2RAY_SERVER_DELAY");
                sendB.putExtra("DELAY", String.valueOf(V2rayCoreManager.getInstance().getConnectedV2rayServerDelay()));
                sendBroadcast(sendB);
            }, "MEASURE_CONNECTED_V2RAY_SERVER_DELAY").start();
        } else {
            this.onDestroy();
        }
        return START_STICKY;
    }

    private void stopAllProcess() {
        if (!stopRequested.compareAndSet(false, true)) return;
        stopping = true;
        heartbeat.removeCallbacks(diagnostics);
        descriptorSent = false;
        isRunning = false;
        stopForeground(true);
        // Request service removal before shutting down the core and closing TUN.
        // A replacement service is started only after the UI's native stop barrier.
        stopSelf();
        final Process oldRelay = process;
        process = null;
        if (oldRelay != null) oldRelay.destroy();
        V2rayCoreManager.getInstance().stopCore();
        final ParcelFileDescriptor oldInterface = mInterface;
        mInterface = null;
        if (oldInterface != null) {
            try { Thread.sleep(100); }
            catch (InterruptedException interrupted) { Thread.currentThread().interrupt(); }
            try { oldInterface.close(); } catch (Exception ignored) { }
        }
        writeDiagnostics();
    }

    private synchronized boolean setup() {
        if (mInterface != null && isRunning) return true;
        stopRequested.set(false);
        stopping = false;
        Intent prepare_intent = prepare(this);
        if (prepare_intent != null) {
            diagnosticError = "vpn_permission_required"; writeDiagnostics();
            return false;
        }
        Builder builder = new Builder();
        builder.setSession(v2rayConfig.REMARK);
        builder.setMtu(1500);
        builder.addAddress("26.26.26.1", 30);

        if (v2rayConfig.BYPASS_SUBNETS == null || v2rayConfig.BYPASS_SUBNETS.isEmpty()) {
            builder.addRoute("0.0.0.0", 0);
        } else {
            for (String subnet : v2rayConfig.BYPASS_SUBNETS) {
                String[] parts = subnet.split("/");
                if (parts.length == 2) {
                    String address = parts[0];
                    int prefixLength = Integer.parseInt(parts[1]);
                    builder.addRoute(address, prefixLength);
                }
            }
        }
        if (v2rayConfig.BLOCKED_APPS != null) {
            for (int i = 0; i < v2rayConfig.BLOCKED_APPS.size(); i++) {
                try {
                    builder.addDisallowedApplication(v2rayConfig.BLOCKED_APPS.get(i));
                } catch (Exception e) {
                    //ignore
                }
            }
        }
        int dnsCount = 0;
        try {
            JSONObject json = new JSONObject(v2rayConfig.V2RAY_FULL_JSON_CONFIG);
            JSONArray servers = json.optJSONObject("dns").optJSONArray("servers");
            if (servers != null) for (int i = 0; i < servers.length(); i++) {
                Object value = servers.get(i);
                String address = value instanceof JSONObject ? ((JSONObject)value).optString("address") : String.valueOf(value);
                if (address.matches("[0-9a-fA-F:.]+") && (address.contains(".") || address.contains(":"))) {
                    try { builder.addDnsServer(address); dnsCount++; } catch (IllegalArgumentException ignored) { }
                }
            }
        } catch (Exception ignored) { }
        if (dnsCount == 0) builder.addDnsServer("1.1.1.1");
        try {
            mInterface.close();
        } catch (Exception e) {
            //ignore
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setMetered(false);
        }

        try {
            mInterface = builder.establish();
            if (mInterface == null) throw new IllegalStateException("VPN establish returned null");
            isRunning = true;
            relayRestarts = 0;
            runTun2socks();
            writeDiagnostics();
            return true;
        } catch (Exception e) {
            diagnosticError = "vpn_establish_failed";
            writeDiagnostics();
            stopAllProcess();
            return false;
        }
    }

    private void runTun2socks() {
        ArrayList<String> cmd = new ArrayList<>(Arrays.asList(new File(getApplicationInfo().nativeLibraryDir, "libtun2socks.so").getAbsolutePath(),
                "--netif-ipaddr", "26.26.26.2",
                "--netif-netmask", "255.255.255.252",
                "--socks-server-addr", "127.0.0.1:" + v2rayConfig.LOCAL_SOCKS5_PORT,
                "--tunmtu", "1500",
                "--sock-path", "sock_path",
                "--enable-udprelay",
                "--loglevel", "error"));
        try {
            ProcessBuilder processBuilder = new ProcessBuilder(cmd);
            processBuilder.redirectErrorStream(true);
            process = processBuilder.directory(getApplicationContext().getFilesDir()).start();
            final Process relay = process;
            new Thread(() -> {
                try {
                    relay.waitFor();
                    descriptorSent = false;
                    if (isRunning && !stopping && process == relay && ++relayRestarts <= 3) {
                        Thread.sleep(300L * relayRestarts);
                        if (isRunning && !stopping && process == relay) runTun2socks();
                    } else if (isRunning && !stopping && process == relay) {
                        diagnosticError = "tunnel_relay_exited";
                        stopAllProcess();
                    }
                } catch (InterruptedException e) {
                    //ignore
                }
            }, "Tun2socks_Thread").start();
            new Thread(() -> { try (java.io.InputStream input = relay.getInputStream()) {
                byte[] buffer = new byte[2048]; while (input.read(buffer) >= 0) { }
            } catch (Exception ignored) { } }, "BR_Tun_Relay_Output").start();
            sendFileDescriptor();
        } catch (Exception e) {
            diagnosticError = "tunnel_relay_start_failed"; writeDiagnostics();
            Log.e("VPN_SERVICE", "FAILED=>", e);
            this.onDestroy();
        }
    }

    private void sendFileDescriptor() {
        String localSocksFile = new File(getApplicationContext().getFilesDir(), "sock_path").getAbsolutePath();
        FileDescriptor tunFd = mInterface.getFileDescriptor();
        new Thread(() -> {
            int tries = 0;
            while (isRunning && mInterface != null) {
                try {
                    Thread.sleep(50L * tries);
                    LocalSocket clientLocalSocket = new LocalSocket();
                    clientLocalSocket.connect(new LocalSocketAddress(localSocksFile, LocalSocketAddress.Namespace.FILESYSTEM));
                    if (!clientLocalSocket.isConnected()) {
                        Log.e("SOCK_FILE", "Unable to connect to localSocksFile [" + localSocksFile + "]");
                    } else {
                        Log.e("SOCK_FILE", "connected to sock file [" + localSocksFile + "]");
                    }
                    OutputStream clientOutStream = clientLocalSocket.getOutputStream();
                    clientLocalSocket.setFileDescriptorsForSend(new FileDescriptor[]{tunFd});
                    clientOutStream.write(32);
                    clientOutStream.flush();
                    descriptorSent = true;
                    writeDiagnostics();
                    clientLocalSocket.setFileDescriptorsForSend(null);
                    clientLocalSocket.shutdownOutput();
                    clientLocalSocket.close();
                    break;
                } catch (Exception e) {
                    Log.e(V2rayVPNService.class.getSimpleName(), "sendFd failed =>", e);
                    if (tries > 5) break;
                    tries += 1;
                }
            }
        }, "sendFd_Thread").start();
    }


    @Override
    public void onDestroy() {
        stopAllProcess();
        super.onDestroy();
    }

    @Override
    public void onRevoke() {
        stopAllProcess();
    }

    @Override
    public boolean onProtect(int socket) {
        return protect(socket);
    }

    @Override
    public Service getService() {
        return this;
    }

    @Override
    public void startService() {
        // Some core versions invoke this callback before runLoop is ready.
        // onStartCommand performs the idempotent setup after startCore returns.
        if (V2rayCoreManager.getInstance().isV2rayCoreRunning()) setup();
    }

    @Override
    public void stopService() {
        stopAllProcess();
    }
}
