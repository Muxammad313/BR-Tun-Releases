import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/models.dart';
import '../fx/anim_icon.dart';
import 'glass_card.dart';
import 'helpers.dart';

/// Displays only usage and validity actually supplied by this subscription.
class SubscriptionSummary extends StatelessWidget {
  const SubscriptionSummary({super.key, required this.subscription});
  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final sub = subscription;
    final p = context.pal;
    final controller = context.read<VpnController>();
    final usage = sub.trafficKnown
        ? '${fmtBytes(sub.usedBytes)} / ${sub.unlimited ? '∞' : fmtBytes(sub.totalBytes)}'
        : tr(context, 'sub_usage_unknown');
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  sub.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: tr(context, 'refresh'),
                onPressed: sub.loading ? null : () => controller.refresh(sub),
                icon: AnimIcon(AI.refresh, size: 21, loop: sub.loading),
              ),
            ],
          ),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              Text(usage, style: TextStyle(fontSize: 12, color: p.muted)),
              Text(
                sub.expires == null
                    ? tr(context, 'sub_expiry_unknown')
                    : '${tr(context, 'expires')}: ${fmtDate(sub.expires!)}',
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
            ],
          ),
          if (sub.trafficKnown && !sub.unlimited) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 4,
                value: (sub.usedBytes / sub.totalBytes).clamp(0.0, 1.0),
                color: context.accent,
                backgroundColor: p.cardBorder,
              ),
            ),
          ],
          if (sub.lastUpdate != null) ...[
            const SizedBox(height: 9),
            Text(
              '${tr(context, 'sub_updated')}: ${fmtDateTime(sub.lastUpdate!)}',
              style: TextStyle(fontSize: 10, color: p.muted),
            ),
          ],
          if (sub.announce.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(
              sub.announce,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 1.4, color: p.muted),
            ),
          ],
        ],
      ),
    );
  }
}
