import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/brand.dart';
import '../../core/l10n.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/sub_parser.dart';
import '../fx/anim_icon.dart';
import '../fx/fx.dart';
import 'gallery_page.dart';
import 'logs_page.dart';
import 'fragment_sheet.dart';
import 'onboarding_page.dart';
import '../widgets/appearance_picker.dart';
import '../widgets/product_shortcuts.dart';
import 'privacy_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsStore>();
    final p = context.pal;

    Widget header(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 22, 6, 10),
      child: Text(
        t,
        style: TextStyle(
          color: p.muted,
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
    );

    Widget card(List<Widget> rows) => Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.cardBorder),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 64, color: p.cardBorder),
            rows[i],
          ],
        ],
      ),
    );

    Widget switchRow(AI icon, String key, String title, [String? desc]) => _Row(
      icon: icon,
      title: tr(context, title),
      subtitle: desc == null ? null : tr(context, desc),
      trailing: Switch(value: s.flag(key), onChanged: (v) => s.toggle(key, v)),
      onTap: () => s.toggle(key, !s.flag(key)),
    );

    Widget navRow(AI icon, String title, String value, VoidCallback onTap) =>
        _Row(
          icon: icon,
          title: tr(context, title),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.muted, fontSize: 16),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ],
          ),
          onTap: onTap,
        );

    final themeName = tr(context, 't_${s.themeMode.name}');
    final langName = languageOptions(
      context,
    ).firstWhere((l) => l.$1 == s.lang, orElse: () => ('auto', '')).$2;
    final routingName = tr(
      context,
      s.routing == 'smart' ? 'route_smart' : 'route_global',
    );
    final dnsName = tr(context, 'dns_${s.dns}');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        header(tr(context, 'appearance')),
        card([
          navRow(
            AI.palette,
            'theme',
            themeName,
            () => showAppearancePicker(context),
          ),
          switchRow(AI.layers, 'flat', 'flat_theme', 'flat_theme_d'),
          _Row(
            icon: AI.palette,
            title: tr(context, 'accent'),
            bottom: Padding(
              padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final a in accents)
                    GestureDetector(
                      onTap: () => s.setAccent(a.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutBack,
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: a.color,
                          border: Border.all(
                            color: s.accentId == a.id
                                ? Colors.white
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: s.accentId == a.id
                            ? Icon(
                                Icons.check_rounded,
                                color: onAccentOf(a.color),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          navRow(
            AI.globe,
            'language',
            langName,
            () => _pick(
              context,
              tr(context, 'language'),
              languageOptions(context),
              s.lang,
              s.setLang,
            ),
          ),
        ]),
        header(tr(context, 'sec_motion')),
        card([
          switchRow(AI.star, 'fx', 'fx_on', 'fx_on_d'),
          switchRow(AI.bell, 'haptics', 'haptics', 'haptics_d'),
          if (kDebugMode)
            _Row(
              icon: AI.bolt,
              title: tr(context, 'gallery'),
              subtitle:
                  '${Fx.effects} ${tr(context, 'effects_word')} + ${AI.values.length} ${tr(context, 'icons_word')}',
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const GalleryPage()),
              ),
            ),
        ]),
        header(tr(context, 'sec_configs')),
        card([
          switchRow(AI.cloud, 'autoUpdate', 'auto_update', 'auto_update_d'),
          switchRow(AI.gauge, 'autoPing', 'auto_ping', 'auto_ping_d'),
          _Row(
            icon: AI.clock,
            title: tr(context, 'ping_timeout'),
            trailing: Text(
              '${s.pingTimeout} ${tr(context, 's')}',
              style: TextStyle(color: p.muted, fontSize: 17),
            ),
            subtitle: tr(context, 'ping_timeout_d'),
            bottom: Slider(
              value: s.pingTimeout.toDouble(),
              min: 2,
              max: 15,
              divisions: 13,
              onChanged: (v) => s.setPingTimeout(v.round()),
            ),
          ),
        ]),
        header(tr(context, 'connection')),
        card([
          switchRow(
            AI.refresh,
            'autoRecover',
            'auto_recover',
            'auto_recover_note',
          ),
          switchRow(
            AI.arrowUp,
            'swipeConnect',
            'swipe_connect',
            'swipe_connect_note',
          ),
          navRow(
            AI.sliders,
            'routing',
            routingName,
            () => _pick(
              context,
              tr(context, 'routing'),
              [
                ('smart', tr(context, 'route_smart')),
                ('global', tr(context, 'route_global')),
              ],
              s.routing,
              s.setRouting,
            ),
          ),
          navRow(
            AI.server,
            'dns',
            dnsName,
            () => _pick(
              context,
              tr(context, 'dns'),
              [
                for (final d in const [
                  'default',
                  'cloudflare',
                  'google',
                  'adguard',
                ])
                  (d, tr(context, 'dns_$d')),
              ],
              s.dns,
              s.setDns,
            ),
          ),
        ]),
        header(tr(context, 'sec_network')),
        card([
          switchRow(AI.layers, 'mux', 'mux', 'mux_d'),
          switchRow(AI.shield, 'fragment', 'fragment', 'fragment_d'),
          navRow(
            AI.sliders,
            'frag_tune',
            fragmentSummary(context, s),
            () => showFragmentSheet(context, s),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Text(
            tr(context, 'apply_next'),
            style: TextStyle(color: p.muted, fontSize: 13),
          ),
        ),
        header(tr(context, 'tools')),
        const ProductShortcuts(),
        card([
          _Row(
            icon: AI.logs,
            title: tr(context, 'nav_logs'),
            trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(tr(context, 'nav_logs'))),
                  body: const LogsPage(),
                ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        header(tr(context, 'backup')),
        card([
          _Row(
            icon: AI.backup,
            title: tr(context, 'backup_secure'),
            trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PrivacyPage()),
            ),
          ),
          _Row(
            icon: AI.restore,
            title: tr(context, 'backup_restore'),
            trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
            onTap: () => _restore(context),
          ),
        ]),
        header(tr(context, 'about')),
        card([
          _Row(
            icon: AI.play,
            title: 'Приветствие',
            subtitle: 'Серебряный щит BR Tun',
            trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const OnboardingPage(preview: true),
              ),
            ),
          ),
          if (kPrivacyUrl.isNotEmpty)
            _Row(
              icon: AI.shield,
              title: tr(context, 'privacy'),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => launchUrl(
                Uri.parse(kPrivacyUrl),
                mode: LaunchMode.externalApplication,
              ),
            ),
          _Row(
            icon: AI.info,
            title: tr(context, 'version'),
            trailing: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (_, snap) => Text(
                snap.hasData
                    ? '${snap.data!.version} (${snap.data!.buildNumber})'
                    : kBrand,
                style: TextStyle(color: p.muted, fontSize: 17),
              ),
            ),
          ),
        ]),
      ],
    );
  }

  Future<void> _restore(BuildContext context) async {
    final c = context.read<VpnController>();
    final ctl = TextEditingController();
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null && d!.text!.contains('"brtun"')) ctl.text = d.text!;
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'backup_restore')),
        content: TextField(
          controller: ctl,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(hintText: tr(ctx, 'backup_hint')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'cancel')),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await c.importBackup(ctl.text);
                if (ctx.mounted) Navigator.pop(ctx);
              } on SubException {
                if (ctx.mounted)
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(tr(ctx, 'backup_bad'))),
                  );
              }
            },
            child: Text(tr(ctx, 'restore')),
          ),
        ],
      ),
    );
  }

  Future<void> _pick(
    BuildContext context,
    String title,
    List<(String, String)> options,
    String current,
    ValueChanged<String> onPick,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = ctx.pal;
        return Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Color.alphaBlend(p.card, p.bgBottom),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: p.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              for (final (id, name) in options)
                ListTile(
                  title: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: id == current
                      ? Icon(Icons.check_rounded, color: ctx.accent)
                      : null,
                  onTap: () {
                    onPick(id);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.bottom,
    this.onTap,
  });
  final AI icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? bottom;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      borderRadius: BorderRadius.circular(26),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimIcon(icon, color: context.accent, size: 28, loop: true),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitle!,
                            style: TextStyle(color: p.muted, fontSize: 14.5),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            if (bottom != null) bottom!,
          ],
        ),
      ),
    );
  }
}
