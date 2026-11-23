import 'dart:io';
import 'engine.dart';
import 'engine_local.dart';
import 'engine_v2ray.dart';

VpnEngine createEngine() => Platform.isAndroid
    ? V2RayEngine()
    : Platform.isWindows
    ? LocalProxyEngine()
    : UnavailableVpnEngine();
