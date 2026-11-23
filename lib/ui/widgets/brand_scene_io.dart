import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

bool get supported3D => Platform.isAndroid;
Widget brandScene(double size, bool motion, Widget fallback) => supported3D
    ? _NativeScene(size: size, motion: motion, fallback: fallback)
    : fallback;

class _NativeScene extends StatefulWidget {
  const _NativeScene({
    required this.size,
    required this.motion,
    required this.fallback,
  });
  final double size;
  final bool motion;
  final Widget fallback;
  @override
  State<_NativeScene> createState() => _NativeSceneState();
}

class _NativeSceneState extends State<_NativeScene>
    with WidgetsBindingObserver {
  WebViewController? _controller;
  bool _ready = false, _failed = false, _foreground = true, _ticker = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      _controller = WebViewController()
        ..setBackgroundColor(Colors.transparent)
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel(
          'BrandScene',
          onMessageReceived: (message) {
            if (!mounted) return;
            if (message.message == 'ready') {
              setState(() => _ready = true);
              _sendMotion();
            }
            if (message.message == 'error') setState(() => _failed = true);
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) =>
                request.url.startsWith(
                  'file:///android_asset/flutter_assets/assets/brand3d/',
                )
                ? NavigationDecision.navigate
                : NavigationDecision.prevent,
            onPageFinished: (_) => _sendMotion(),
            onWebResourceError: (error) {
              if (mounted && error.isForMainFrame == true)
                setState(() => _failed = true);
            },
          ),
        )
        ..loadFlutterAsset('assets/brand3d/index.html');
    } catch (_) {
      _failed = true;
    }
  }

  void _sendMotion() {
    final active = widget.motion && _foreground && _ticker;
    _controller
        ?.runJavaScript(
          'window.brtunMotion?.($active, ${_foreground && _ticker});',
        )
        .catchError((_) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ticker = TickerMode.of(context);
    _sendMotion();
  }

  @override
  void didUpdateWidget(_NativeScene old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) _sendMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sendMotion();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller
        ?.runJavaScript('window.brtunMotion?.(false, false);')
        .catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _failed || _controller == null
      ? widget.fallback
      : SizedBox.square(
          dimension: widget.size,
          child: Stack(
            children: [
              if (!_ready) widget.fallback,
              WebViewWidget(
                controller: _controller!,
                gestureRecognizers: {
                  Factory<OneSequenceGestureRecognizer>(
                    () => EagerGestureRecognizer(),
                  ),
                },
              ),
            ],
          ),
        );
}
