import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../fx/anim_icon.dart';
import '../widgets/glass_card.dart';
import '../widgets/server_tile.dart';
import '../widgets/status_pill.dart';
import 'add_sheet.dart';
import '../widgets/import_mark.dart';

/// Вкладка «Конфиги»: отдельные конфиги (vless://, vmess:// …), добавленные вручную, из QR или файла.
class ConfigsPage extends StatelessWidget {
  const ConfigsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final p = context.pal;
    final list = c.configs;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        const FxIn(kind: FxKind.popIn, child: StatusPill()),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, 'all'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 3,
                width: 40,
                decoration: BoxDecoration(
                  color: context.accent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Pressable(
              kind: PressKind.pop,
              onTap: () => showAddSheet(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.cardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimIcon(AI.plus, size: 22, color: p.text, loop: true),
                    const SizedBox(width: 8),
                    Text(
                      tr(context, 'add'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            Text(
              '${list.length}',
              style: TextStyle(color: p.muted, fontSize: 16),
            ),
            IconButton(
              onPressed: list.isEmpty ? null : () => c.pingMany(list),
              icon: AnimIcon(
                AI.refresh,
                color: p.text,
                size: 26,
                replayKey: c.pinging.length,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Column(
              children: [
                FxIn(
                  kind: FxKind.elasticIn,
                  duration: const Duration(milliseconds: 900),
                  child: const ImportMark(size: 104),
                ),
                const SizedBox(height: 14),
                FxIn(
                  kind: FxKind.blurRise,
                  delay: const Duration(milliseconds: 200),
                  child: Text(
                    tr(context, 'no_configs'),
                    style: TextStyle(color: p.muted, fontSize: 17),
                  ),
                ),
                const SizedBox(height: 20),
                FxIn(
                  kind: FxKind.slideUpFade,
                  delay: const Duration(milliseconds: 320),
                  child: MetalButton(
                    text: tr(context, 'add'),
                    icon: AI.plus,
                    onPressed: () => showAddSheet(context),
                  ),
                ),
              ],
            ),
          )
        else
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < list.length; i++)
                  ServerTile(node: list[i], index: i, isConfig: true),
              ],
            ),
          ),
      ],
    );
  }
}
