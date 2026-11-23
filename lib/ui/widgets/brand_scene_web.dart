import 'dart:js_interop';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

const bool supported3D = true;
Widget brandScene(double size, bool motion, Widget fallback) =>
    _WebScene(size: size, motion: motion);

class _WebScene extends StatefulWidget {
  const _WebScene({required this.size, required this.motion});
  final double size;
  final bool motion;
  @override
  State<_WebScene> createState() => _WebSceneState();
}

class _WebSceneState extends State<_WebScene> {
  web.HTMLIFrameElement? _frame;
  void _sendMotion() {
    _frame?.contentWindow?.postMessage(
      {
        'type': 'brtun-brand-motion',
        'motion': widget.motion,
        'visible': true,
      }.jsify(),
      '*'.toJS,
    );
  }

  @override
  void didUpdateWidget(_WebScene old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) _sendMotion();
  }

  @override
  void dispose() {
    _frame?.contentWindow?.postMessage(
      {'type': 'brtun-brand-motion', 'motion': false, 'visible': false}.jsify(),
      '*'.toJS,
    );
    _frame = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: HtmlElementView.fromTagName(
      tagName: 'iframe',
      onElementCreated: (element) {
        final frame = element as web.HTMLIFrameElement;
        _frame = frame;
        frame.src = 'assets/assets/brand3d/index.html';
        frame.title = 'Объёмная эмблема BR Tun. Потяни, чтобы повернуть.';
        frame.style.border = '0';
        frame.style.width = '100%';
        frame.style.height = '100%';
        frame.style.background = 'transparent';
        frame.addEventListener('load', ((web.Event _) => _sendMotion()).toJS);
      },
    ),
  );
}
