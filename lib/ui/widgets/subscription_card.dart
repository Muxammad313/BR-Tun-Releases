import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/models.dart';
import '../fx/anim_icon.dart';
import 'glass_card.dart';
import 'helpers.dart';
import 'server_tile.dart';

/// Карточка подписки на главной (как в Happ): название, время обновления, трафик, срок, список серверов.
class SubscriptionCard extends StatelessWidget {
  const SubscriptionCard({super.key, required this.sub});
  final Subscription sub;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final p = context.pal;
    final progress = sub.unlimited
        ? 0.0
        : (sub.usedBytes / sub.totalBytes).clamp(0.0, 1.0);
    final usage = sub.trafficKnown
        ? '${fmtBytes(sub.usedBytes)}/${sub.unlimited ? '∞' : fmtBytes(sub.totalBytes)}'
        : tr(context, 'sub_usage_unknown');
    final updated = sub.lastUpdate == null
        ? ''
        : '${fmtDateTime(sub.lastUpdate!)} | ';

    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => c.toggleExpanded(sub),
                  icon: AnimatedRotation(
                    turns: sub.expanded ? 0 : -0.25,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: p.text,
                      size: 30,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sub.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$updated${tr(context, 'auto_update_short')} - ${sub.updateHours} ${tr(context, 'h')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                sub.loading
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: FxLoader(kind: LoaderKind.arc, size: 22),
                      )
                    : IconButton(
                        tooltip: tr(context, 'refresh'),
                        onPressed: () => _refresh(context, c),
                        icon: AnimIcon(
                          AI.refresh,
                          color: p.text,
                          replayKey: sub.lastUpdate,
                        ),
                      ),
                IconButton(
                  tooltip: tr(context, 'ping_all'),
                  onPressed: () => c.pingSub(sub),
                  icon: AnimIcon(
                    AI.gauge,
                    color: p.text,
                    replayKey: c.pinging.length,
                  ),
                ),
                IconButton(
                  onPressed: () => showSubMenu(context, sub),
                  icon: Icon(Icons.more_horiz_rounded, color: p.text),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 14, 10),
            child: Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _info(context),
                  icon: AnimIcon(AI.info, color: context.accent, loop: true),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: progress),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, __) => LinearProgressIndicator(
                            value: v,
                            minHeight: 24,
                            backgroundColor: p.card,
                            color: context.accent.withOpacity(0.55),
                          ),
                        ),
                        Text(
                          usage,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (sub.expires != null) ...[
                  const SizedBox(width: 12),
                  Text(
                    '${tr(context, 'expires')}: ${fmtDate(sub.expires!)}',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ],
                if (sub.supportUrl.isNotEmpty)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => launchUrl(
                      Uri.parse(sub.supportUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const AnimIcon(
                      AI.send,
                      color: Color(0xFF38BDF8),
                      loop: true,
                      duration: Duration(seconds: 3),
                    ),
                  ),
              ],
            ),
          ),
          if (sub.announce.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                sub.announce,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: sub.expanded
                ? Column(
                    children: [
                      for (var i = 0; i < sub.servers.length; i++)
                        ServerTile(node: sub.servers[i], index: i),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Future<void> _refresh(BuildContext context, VpnController c) async {
    final ok = await c.refresh(sub);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr(context, ok ? 'updated' : 'update_failed'))),
    );
  }

  void _info(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sub.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${tr(ctx, 'servers_count')}: ${sub.servers.length}'),
            const SizedBox(height: 8),
            SelectableText(sub.url, style: const TextStyle(fontSize: 12.5)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: sub.url));
              Navigator.pop(ctx);
            },
            child: Text(tr(ctx, 'menu_copy_url')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'close')),
          ),
        ],
      ),
    );
  }
}

/// Меню подписки: обновить, пинг, редактировать, копировать ссылку, удалить.
Future<void> showSubMenu(BuildContext context, Subscription sub) {
  final c = context.read<VpnController>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final p = ctx.pal;
      Widget item(AI i, String t, VoidCallback f, {Color? color}) => ListTile(
        leading: AnimIcon(i, color: color ?? p.text, loop: true),
        title: Text(
          t,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: color,
          ),
        ),
        onTap: () {
          Navigator.pop(ctx);
          f();
        },
      );
      return Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Color.alphaBlend(p.card, p.bgBottom),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: p.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item(AI.refresh, tr(ctx, 'menu_update'), () => c.refresh(sub)),
            item(AI.gauge, tr(ctx, 'menu_ping'), () => c.pingSub(sub)),
            item(AI.sliders, tr(ctx, 'menu_edit'), () => _edit(context, sub)),
            item(AI.copy, tr(ctx, 'menu_copy_url'), () {
              Clipboard.setData(ClipboardData(text: sub.url));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(tr(context, 'copied'))));
            }),
            item(
              AI.trash,
              tr(ctx, 'menu_delete'),
              () => _confirmDelete(context, sub),
              color: p.bad,
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _edit(BuildContext context, Subscription sub) {
  final c = context.read<VpnController>();
  final name = TextEditingController(text: sub.name);
  final url = TextEditingController(text: sub.url);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr(ctx, 'menu_edit')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: name,
            decoration: InputDecoration(labelText: tr(ctx, 'name')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: url,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(labelText: tr(ctx, 'sub_link')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr(ctx, 'cancel')),
        ),
        FilledButton(
          onPressed: () {
            c.rename(sub, name.text, url.text);
            Navigator.pop(ctx);
          },
          child: Text(tr(ctx, 'save')),
        ),
      ],
    ),
  );
}

Future<void> _confirmDelete(BuildContext context, Subscription sub) {
  final c = context.read<VpnController>();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr(ctx, 'delete_sub_q')),
      content: Text(sub.name),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr(ctx, 'cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ctx.pal.bad),
          onPressed: () {
            c.removeSubscription(sub);
            Navigator.pop(ctx);
          },
          child: Text(tr(ctx, 'menu_delete')),
        ),
      ],
    ),
  );
}
