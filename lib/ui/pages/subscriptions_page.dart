import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/models.dart';
import '../fx/anim_icon.dart';
import '../fx/flag_icon.dart';
import '../widgets/glass_card.dart';
import '../widgets/helpers.dart';
import '../widgets/status_pill.dart';
import '../widgets/subscription_card.dart';
import '../widgets/subscription_summary.dart';
import 'add_sheet.dart';

/// Вкладка «Подписки»: вкладки подписок, поиск, сортировка по пингу, «Добавить», список конфигов.
class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  int _i = 0;
  String _q = '';
  bool _sortPing = false;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final p = context.pal;
    final subs = c.subscriptions;
    if (_i >= subs.length) _i = subs.isEmpty ? 0 : subs.length - 1;
    final sub = subs.isEmpty ? null : subs[_i];

    var list = sub == null ? <ServerNode>[] : List<ServerNode>.of(sub.servers);
    if (_q.trim().isNotEmpty) {
      final q = _q.trim().toLowerCase();
      list = list
          .where(
            (n) =>
                n.name.toLowerCase().contains(q) ||
                n.kind.contains(q) ||
                n.host.toLowerCase().contains(q),
          )
          .toList();
    }
    if (_sortPing) {
      int rank(ServerNode n) =>
          c.pings[n.id] ?? 1 << 30; // без ответа — в конец
      list.sort((a, b) => rank(a).compareTo(rank(b)));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        const FxIn(kind: FxKind.popIn, child: StatusPill()),
        const SizedBox(height: 14),
        if (subs.isNotEmpty)
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < subs.length; i++)
                  Pressable(
                    kind: PressKind.soft,
                    onTap: () => setState(() => _i = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            subs[i].name,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: i == _i
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: i == _i ? p.text : p.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            height: 3,
                            width: i == _i ? 60 : 0,
                            decoration: BoxDecoration(
                              color: context.accent,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            _AddButton(onTap: () => showAddSheet(context)),
            const Spacer(),
            Text(
              '${list.length}',
              style: TextStyle(color: p.muted, fontSize: 16),
            ),
            IconButton(
              onPressed: () => c.refreshAll(),
              icon: AnimIcon(
                AI.refresh,
                color: p.text,
                size: 26,
                replayKey: c.subscriptions.map((s) => s.lastUpdate).join(),
              ),
            ),
          ],
        ),
        if (sub != null) ...[
          SubscriptionSummary(subscription: sub),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(
                    hintText: tr(context, 'search'),
                    filled: true,
                    fillColor: p.card,
                    isDense: true,
                    prefixIcon: Padding(
                      padding: const EdgeInsets.all(12),
                      child: AnimIcon(
                        AI.search,
                        size: 20,
                        color: p.muted,
                        loop: true,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Pressable(
                kind: PressKind.pop,
                onTap: () {
                  setState(() => _sortPing = !_sortPing);
                  if (_sortPing) c.pingSub(sub);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: _sortPing ? context.accent : p.card,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: AnimIcon(
                    AI.signal,
                    size: 22,
                    color: _sortPing ? context.onAccent : p.text,
                    active: _sortPing,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (sub == null)
          Padding(
            padding: const EdgeInsets.only(top: 60),
            child: Column(
              children: [
                FxLoop(
                  kind: FxLoopKind.float,
                  child: AnimIcon(
                    AI.layers,
                    size: 64,
                    color: p.muted,
                    loop: true,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  tr(context, 'no_subs'),
                  style: TextStyle(color: p.muted, fontSize: 16),
                ),
              ],
            ),
          )
        else
          Appear(
            index: 0,
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 8),
                      AnimIcon(
                        AI.cloud,
                        size: 34,
                        color: context.accent,
                        loop: sub.loading,
                        active: !sub.loading,
                        replayKey: sub.lastUpdate,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sub.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${sub.servers.length} ${tr(context, 'configs_word')}',
                              style: TextStyle(color: p.muted, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => showSubMenu(context, sub),
                        icon: Icon(Icons.more_vert_rounded, color: p.text),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        tr(context, 'nothing_found'),
                        style: TextStyle(color: p.muted),
                      ),
                    ),
                  for (var i = 0; i < list.length; i++)
                    Appear(
                      index: i,
                      kind: FxKind.slideLeftFade,
                      child: _Row(node: list[i]),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Pressable(
      kind: PressKind.pop,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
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
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

/// Строка конфига: радио, цветная плашка протокола, флаг, имя, замаскированный адрес.
class _Row extends StatelessWidget {
  const _Row({required this.node});
  final ServerNode node;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final p = context.pal;
    final selected = c.selected?.id == node.id;
    final col = protoColor(
      node.kind,
      light: Theme.of(context).brightness == Brightness.light,
    );
    final ping = c.pings[node.id];
    return Pressable(
      kind: PressKind.soft,
      onTap: () => c.select(node),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? context.accent.withOpacity(.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
              child: Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                key: ValueKey(selected),
                color: selected ? context.accent : p.muted,
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: col.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                node.kind == 'hy2' ? 'HY2' : node.kind.toUpperCase(),
                style: TextStyle(
                  color: col,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
            ),
            const SizedBox(width: 10),
            FlagIcon(node.cc, height: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16),
                  ),
                  Text(
                    maskHost(node.host),
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            if (c.pings.containsKey(node.id))
              Text(
                ping == null ? tr(context, 'na') : '$ping${tr(context, 'ms')}',
                style: TextStyle(
                  color: ping == null
                      ? p.muted
                      : (ping < 120 ? p.good : p.warn),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
