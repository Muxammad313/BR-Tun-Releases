import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/settings.dart';
import '../../vpn/controller.dart';
import '../../vpn/engine.dart';
import '../../vpn/models.dart';
import '../fx/anim_icon.dart';
import '../widgets/cinematic_brand.dart';
import '../widgets/connect_button.dart';
import '../widgets/connection_action.dart';
import '../widgets/glass_card.dart';
import '../widgets/helpers.dart';
import '../widgets/server_tile.dart';
import '../widgets/subscription_summary.dart';
import '../widgets/speed_graph.dart';
import 'add_sheet.dart';
import 'settings_page.dart';
import 'tools.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  bool _favorites = false, _showSearch = false, _refreshing = false;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await context.read<VpnController>().refreshAll();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>(), p = context.pal;
    final on = c.status == VpnStatus.connected;
    final query = _search.text.trim().toLowerCase();
    final nodes = c.allNodes
        .where(
          (n) =>
              (!_favorites || c.isPinned(n)) &&
              '${n.name} ${n.cc} ${n.protocol}'.toLowerCase().contains(query),
        )
        .toList();
    nodes.sort((a, b) {
      final favorite = (c.isPinned(b) ? 1 : 0) - (c.isPinned(a) ? 1 : 0);
      return favorite != 0
          ? favorite
          : (c.pings[a.id] ?? 999999).compareTo(c.pings[b.id] ?? 999999);
    });
    final visibleIds = nodes.map((node) => node.id).toSet();
    final status = tr(context, switch (c.status) {
      VpnStatus.connected => 'connected',
      VpnStatus.connecting => 'connecting',
      VpnStatus.disconnecting => 'disconnecting',
      VpnStatus.reconnecting => 'reconnecting',
      VpnStatus.disconnected => 'ready',
    });
    return RefreshIndicator(
      onRefresh: () async {
        if (context.read<SettingsStore>().swipeConnect &&
            c.status == VpnStatus.disconnected &&
            c.hasAnything) {
          await requestVpnToggle(context, swipe: true);
        } else {
          await _refresh();
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 115),
        children: [
          Row(
            children: [
              const CinematicBrand(size: 42),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'BR TUN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: tr(context, 'add'),
                onPressed: () => showAddSheet(context),
                icon: const AnimIcon(AI.plus, size: 24),
              ),
              IconButton(
                tooltip: tr(context, 'settings'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      backgroundColor: context.pal.bgBottom,
                      appBar: AppBar(title: Text(tr(context, 'settings'))),
                      body: const SettingsPage(),
                    ),
                  ),
                ),
                icon: const AnimIcon(AI.gear, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: LayoutBuilder(
              builder: (ctx, box) {
                final power = ConnectButton(
                  status: c.status,
                  uptime: c.uptime,
                  onTap: () => requestVpnToggle(context),
                  size: 196,
                );
                final information = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: Text(
                        status,
                        key: ValueKey(status),
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: on ? p.good : p.text,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      c.selected?.isAuto == true
                          ? tr(context, 'auto_pick')
                          : c.selected?.name ?? tr(context, 'add_subscription'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => showIpInfo(context),
                          icon: const AnimIcon(AI.globe, size: 17),
                          label: Text(tr(context, 'my_ip')),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => showSpeedTest(context),
                          icon: const AnimIcon(AI.gauge, size: 17),
                          label: Text(tr(context, 'speed')),
                        ),
                      ],
                    ),
                  ],
                );
                if (box.maxWidth >= 600)
                  return Row(
                    children: [
                      power,
                      const SizedBox(width: 24),
                      Expanded(child: information),
                    ],
                  );
                return Column(
                  children: [power, const SizedBox(height: 6), information],
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          for (final sub in c.subscriptions.where(
            (sub) =>
                (!_favorites && query.isEmpty) ||
                sub.servers.any((server) => visibleIds.contains(server.id)),
          ))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SubscriptionSummary(subscription: sub),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${tr(context, 'servers')} · ${nodes.length}',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: tr(context, 'search'),
                onPressed: () => setState(() => _showSearch = !_showSearch),
                icon: const AnimIcon(AI.search, size: 21),
              ),
              IconButton(
                tooltip: tr(context, 'refresh'),
                onPressed: _refreshing ? null : _refresh,
                icon: AnimIcon(AI.refresh, size: 21, loop: _refreshing),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                avatar: const Icon(Icons.star_outline_rounded, size: 17),
                label: Text(
                  '${tr(context, 'favorites')} · ${c.pinnedNodes.length}',
                ),
                selected: _favorites,
                onSelected: (v) => setState(() => _favorites = v),
              ),
              ChoiceChip(
                label: Text(tr(context, 'auto_pick')),
                selected: c.selected?.isAuto == true,
                onSelected: c.hasAnything
                    ? (_) => c.select(ServerNode.auto)
                    : null,
              ),
              ActionChip(
                avatar: const Icon(Icons.network_ping_rounded, size: 17),
                label: Text(tr(context, 'quality_run')),
                onPressed: c.pinging.isEmpty && c.allNodes.isNotEmpty
                    ? () => c.pingMany(c.allNodes)
                    : null,
              ),
            ],
          ),
          if (_showSearch)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr(context, 'search'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 10),
          if (nodes.isEmpty)
            GlassCard(
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: AnimIcon(AI.folder, size: 42, loop: true),
                  ),
                  Text(
                    tr(context, _favorites ? 'favorites_empty' : 'home_empty'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.muted, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  if (!_favorites)
                    FilledButton.icon(
                      onPressed: () => showAddSheet(context),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(tr(context, 'add')),
                    ),
                ],
              ),
            )
          else
            GlassCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < nodes.length; i++)
                    ServerTile(
                      node: nodes[i],
                      index: i,
                      isConfig: c.configs.any((n) => n.id == nodes[i].id),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          GlassCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              shape: const Border(),
              title: Text(
                tr(context, 'connection_pulse'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              leading: const AnimIcon(AI.signal, size: 24),
              childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _rate(context, 'download', on ? c.downBps : null),
                    ),
                    Expanded(
                      child: _rate(context, 'upload', on ? c.upBps : null),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SpeedGraph(down: c.downHist, up: c.upHist, height: 85),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${tr(context, 'session_traffic')}: ↓ ${fmtBytes(c.sessionDown.round())}  ↑ ${fmtBytes(c.sessionUp.round())}',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rate(BuildContext context, String key, int? rate) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        tr(context, key),
        style: TextStyle(color: context.pal.muted, fontSize: 12),
      ),
      const SizedBox(height: 4),
      Text(
        rate == null ? '—' : '${(rate / 1000000).toStringAsFixed(2)} MB/s',
        style: const TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}
