import 'engine.dart';
import 'engine_provider_web.dart'
    if (dart.library.io) 'engine_provider_native.dart'
    as platform;

VpnEngine createEngine() => platform.createEngine();
