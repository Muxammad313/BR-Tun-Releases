import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/speed_test.dart';
import '../fx/anim_icon.dart';
import '../fx/flag_icon.dart';
import '../fx/fx.dart';
import '../widgets/glass_card.dart';

Widget _sheet(BuildContext ctx, Widget child) {
  final p = ctx.pal;
  return Container(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .85),
    margin: const EdgeInsets.all(12),
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
    decoration: BoxDecoration(
      color: Color.alphaBlend(p.card, p.bgBottom),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: p.cardBorder),
    ),
    child: SingleChildScrollView(child: child),
  );
}

/// Окно «Мой IP»: адрес, страна, город, провайдер — чтобы убедиться, что VPN работает.
Future<void> showIpInfo(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  builder: (ctx) => _sheet(ctx, const _IpBody()),
);

class _IpBody extends StatefulWidget {
  const _IpBody();
  @override
  State<_IpBody> createState() => _IpBodyState();
}

class _IpBodyState extends State<_IpBody> {
  late final _controller = context.read<VpnController>();
  late Future<IpInfo?> _request = _controller.ipInfo();
  @override
  Widget build(BuildContext context) => FutureBuilder<IpInfo?>(
    future: _request,
    builder: (ctx, snap) {
      final p = ctx.pal;
      final done = snap.connectionState == ConnectionState.done;
      final d = snap.data;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Внешний IP',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          if (!done)
            const FxLoader(kind: LoaderKind.orbit, size: 56)
          else if (d == null) ...[
            Icon(Icons.public_off_outlined, color: p.warn, size: 42),
            const SizedBox(height: 12),
            Text(
              tr(ctx, 'ip_fail'),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => setState(() => _request = _controller.ipInfo()),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Повторить проверку'),
            ),
          ] else ...[
            FlagIcon(d.cc, height: 36),
            const SizedBox(height: 14),
            SelectableText(
              d.ip,
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (d.country.isNotEmpty || d.city.isNotEmpty)
              Text(
                [d.country, d.city].where((v) => v.isNotEmpty).join(', '),
                style: TextStyle(color: p.muted),
              ),
            if (d.isp.isNotEmpty) Text(d.isp, style: TextStyle(color: p.muted)),
            const SizedBox(height: 10),
            Text(
              d.route == 'brtun'
                  ? 'Проверено через BR Tun'
                  : 'Проверено по текущему маршруту устройства',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: p.muted),
            ),
          ],
          const SizedBox(height: 18),
          MetalButton(
            text: tr(ctx, 'close'),
            height: 50,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      );
    },
  );
}

/// Окно «Тест скорости»: большое число Мбит/с и анимированный спидометр.
Future<void> showSpeedTest(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isDismissible: true,
    builder: (ctx) => _sheet(ctx, const _SpeedBody()),
  );
}

class _SpeedBody extends StatefulWidget {
  const _SpeedBody();

  @override
  State<_SpeedBody> createState() => _SpeedBodyState();
}

class _SpeedBodyState extends State<_SpeedBody> {
  StreamSubscription<double>? _sub;
  double _mbps = 0;
  bool _running = false, _done = false, _failed = false;

  void _start() {
    setState(() {
      _running = true;
      _done = false;
      _failed = false;
      _mbps = 0;
    });
    _sub?.cancel();
    _sub = speedTest().listen(
      (v) {
        if (mounted) setState(() => _mbps = v);
      },
      onError: (_) {
        if (mounted)
          setState(() {
            _running = false;
            _failed = true;
          });
      },
      onDone: () {
        if (mounted)
          setState(() {
            _running = false;
            _done = _mbps > 0;
            _failed = _mbps == 0;
          });
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr(context, 'speed_test'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        AnimIcon(
          AI.gauge,
          size: 76,
          color: context.accent,
          loop: _running,
          stroke: 1.6,
          replayKey: _done,
        ),
        const SizedBox(height: 8),
        FxCountUp(
          value: _mbps,
          duration: const Duration(milliseconds: 250),
          format: (v) => v.toStringAsFixed(v < 10 ? 1 : 0),
          style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w900),
        ),
        Text(
          tr(context, 'mbps'),
          style: TextStyle(color: p.muted, fontSize: 16),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 22,
          child: _failed
              ? Text(tr(context, 'speed_fail'), style: TextStyle(color: p.bad))
              : (_done
                    ? const FxStatus(kind: StatusKind.check, size: 22)
                    : null),
        ),
        const SizedBox(height: 14),
        MetalButton(
          text: tr(
            context,
            _running ? 'testing' : (_done ? 'again' : 'start_test'),
          ),
          icon: AI.bolt,
          onPressed: _running ? null : _start,
          loading: false,
          height: 54,
        ),
        const SizedBox(height: 12),
        Text(
          tr(context, 'speed_probe_note'),
          textAlign: TextAlign.center,
          style: TextStyle(color: p.muted, fontSize: 11, height: 1.4),
        ),
      ],
    );
  }
}
