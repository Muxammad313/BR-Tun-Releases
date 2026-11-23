import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/models.dart';
import '../fx/anim_icon.dart';
import '../fx/flag_icon.dart';
import '../fx/fx.dart' show fxEnabled;
import 'glass_card.dart';
import '../pages/server_details.dart';

/// Строка сервера: флаг, имя, «VLESS / TCP / REALITY», пинг. Нажатие выбирает, долгое нажатие — меню.
class ServerTile extends StatelessWidget {
  const ServerTile({
    super.key,
    required this.node,
    this.index = 0,
    this.isConfig = false,
  });
  final ServerNode node;
  final int index;
  final bool isConfig; // конфиг, добавленный вручную (можно удалить отдельно)

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final p = context.pal;
    final selected = c.selected?.id == node.id;
    final motion = fxEnabled(context);
    final hasPing = c.pings.containsKey(node.id);
    final ping = c.pings[node.id];
    final loading = c.pinging.contains(node.id);
    final pingColor = ping == null
        ? p.muted
        : (ping < 120 ? p.good : (ping < 300 ? p.warn : p.bad));
    final title = node.isAuto ? tr(context, 'auto_pick') : node.name;
    final subtitle = node.isAuto ? tr(context, 'auto_pick_d') : node.protocol;

    return Appear(
      index: index,
      child: InkWell(
        onTap: () => c.select(node),
        onLongPress: node.isAuto
            ? null
            : () => showNodeMenu(context, node, isConfig: isConfig),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(
            color: selected
                ? context.accent.withOpacity(0.18)
                : Colors.transparent,
            border: Border(
              left: BorderSide(
                color: selected ? context.accent : Colors.transparent,
                width: 4,
              ),
              top: BorderSide(color: p.cardBorder),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              node.isAuto
                  ? Container(
                      width: 42,
                      height: 32,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.lerp(context.accent, Colors.white, .35)!,
                            context.accent,
                            Color.lerp(context.accent, Colors.black, .3)!,
                          ],
                        ),
                      ),
                      child: Center(
                        child: AnimIcon(
                          AI.star,
                          size: 20,
                          color: context.onAccent,
                          loop: true,
                          duration: const Duration(milliseconds: 2800),
                        ),
                      ),
                    )
                  : SizedBox(
                      width: 42,
                      child: Center(
                        child: AnimatedScale(
                          scale: selected && motion ? 1.15 : 1,
                          duration: motion
                              ? const Duration(milliseconds: 270)
                              : Duration.zero,
                          curve: Curves.easeOutBack,
                          child: FlagIcon(node.cc, height: 24),
                        ),
                      ),
                    ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (node.isAuto) ...[
                          const SizedBox(width: 6),
                          AnimIcon(
                            AI.bolt,
                            size: 18,
                            color: p.warn,
                            loop: true,
                            duration: const Duration(milliseconds: 2600),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              if (!node.isAuto)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: loading
                      ? const SizedBox(
                          key: ValueKey('l'),
                          width: 26,
                          height: 16,
                          child: FxLoader(kind: LoaderKind.dots, size: 22),
                        )
                      : Text(
                          hasPing
                              ? (ping == null
                                    ? tr(context, 'na')
                                    : '$ping${tr(context, 'ms')}')
                              : '',
                          key: ValueKey('$hasPing$ping'),
                          style: TextStyle(
                            color: pingColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              const SizedBox(width: 6),
              if (!node.isAuto)
                IconButton(
                  tooltip: tr(context, c.isPinned(node) ? 'unpin' : 'pin'),
                  onPressed: () => c.togglePin(node),
                  visualDensity: VisualDensity.compact,
                  icon: AnimatedSwitcher(
                    duration: motion
                        ? const Duration(milliseconds: 210)
                        : Duration.zero,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Icon(
                      c.isPinned(node)
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      key: ValueKey(c.isPinned(node)),
                      color: c.isPinned(node) ? context.accent : p.muted,
                      size: 21,
                    ),
                  ),
                ),
              IconButton(
                tooltip: tr(context, 'more'),
                onPressed: () =>
                    showNodeMenu(context, node, isConfig: isConfig),
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.more_horiz_rounded, color: p.muted, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Нижнее меню действий для сервера.
Future<void> showNodeMenu(
  BuildContext context,
  ServerNode node, {
  bool isConfig = false,
}) {
  final c = context.read<VpnController>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final p = ctx.pal;
      Widget item(Widget i, String t, VoidCallback f, {Color? color}) =>
          ListTile(
            leading: i,
            title: Text(
              t,
              style: TextStyle(fontWeight: FontWeight.w700, color: color),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  FlagIcon(node.cc, height: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            item(
              const AnimIcon(AI.sliders),
              tr(ctx, 'server_details'),
              () => showServerDetails(context, node, isConfig: isConfig),
            ),
            item(
              AnimIcon(
                AI.gauge,
                color: p.text,
                loop: true,
                duration: const Duration(seconds: 3),
              ),
              tr(ctx, 'menu_ping'),
              () => c.pingMany([node]),
            ),
            item(
              AnimIcon(
                AI.bookmark,
                color: p.text,
                loop: true,
                duration: const Duration(seconds: 3),
              ),
              c.isPinned(node) ? tr(ctx, 'menu_unpin') : tr(ctx, 'menu_pin'),
              () => c.togglePin(node),
            ),
            item(
              AnimIcon(
                AI.copy,
                color: p.text,
                loop: true,
                duration: const Duration(seconds: 3),
              ),
              tr(ctx, 'menu_copy'),
              () {
                Clipboard.setData(ClipboardData(text: node.link));
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(tr(context, 'copied'))));
              },
            ),
            if (isConfig)
              item(
                AnimIcon(
                  AI.trash,
                  color: p.bad,
                  loop: true,
                  duration: const Duration(seconds: 3),
                ),
                tr(ctx, 'menu_delete'),
                () => c.removeConfig(node),
                color: p.bad,
              ),
          ],
        ),
      );
    },
  );
}
