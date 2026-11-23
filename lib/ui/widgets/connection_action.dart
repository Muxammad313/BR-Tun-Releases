import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/settings.dart';
import '../../core/l10n.dart';
import '../../vpn/controller.dart';
import '../../vpn/engine.dart';
import '../fx/fx.dart';
import '../pages/add_sheet.dart';

Future<void> requestVpnToggle(
  BuildContext context, {
  bool swipe = false,
}) async {
  final c = context.read<VpnController>(), s = context.read<SettingsStore>();
  if (!kIsWeb &&
      defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.windows) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr(context, 'platform_unavailable'))),
    );
    return;
  }
  if (c.busy) return;
  if (c.status != VpnStatus.connected && !c.hasAnything) {
    await showAddSheet(context);
    return;
  }
  if (c.status != VpnStatus.connected &&
      (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) &&
      !s.proxyConsent) {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'proxy_consent_title')),
        content: Text(tr(ctx, 'proxy_consent_note')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr(ctx, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(ctx, 'connect')),
          ),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return;
    s.acceptProxy();
  }
  if (!context.mounted) return;
  if (swipe && s.haptics) {
    unawaited(HapticFeedback.mediumImpact());
  } else {
    haptic(context);
  }
  await c.toggle();
  if (context.mounted && c.lastError != null)
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(c.lastError!)));
}
