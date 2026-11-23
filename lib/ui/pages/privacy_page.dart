import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/settings.dart';
import '../../vpn/controller.dart';
import '../../vpn/backup_cipher.dart';
import '../fx/anim_icon.dart';
import '../widgets/glass_card.dart';

class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key});
  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  final _password = TextEditingController(), _backup = TextEditingController();
  bool _busy = false;
  String? _message;
  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    _backup.dispose();
    super.dispose();
  }

  Future<void> _crypt(bool decrypt) async {
    if (_busy) return;
    if (_password.text.length < 10) {
      setState(() => _message = 'backup_short');
      return;
    }
    final c = context.read<VpnController>();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (decrypt) {
        final plain = await BackupCipher.decrypt(_backup.text, _password.text);
        if (!mounted) return;
        await c.importBackup(plain);
      } else {
        final encrypted = await BackupCipher.encrypt(
          c.exportBackup(),
          _password.text,
        );
        if (!mounted) return;
        await Clipboard.setData(ClipboardData(text: encrypted));
      }
      if (mounted)
        setState(() => _message = decrypt ? 'backup_restored' : 'backup_done');
    } catch (_) {
      if (mounted) setState(() => _message = 'backup_invalid');
    } finally {
      if (mounted) {
        _password.clear();
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _report() async {
    final c = context.read<VpnController>(), s = context.read<SettingsStore>();
    // Deliberately construct an allowlisted report; never copy raw logs or links.
    await Clipboard.setData(
      ClipboardData(
        text:
            'BR Tun 0.6\nstatus=${c.status.name}\nsubscriptions=${c.subscriptions.length}\nconfigs=${c.configs.length}\nchecks=${c.history.latency.values.fold<int>(0, (v, e) => v + e.length)}\nrouting=${s.routing == 'global' ? 'global' : 'smart'}\nmux=${s.mux}\nfragment=${s.fragment}',
      ),
    );
    if (mounted) setState(() => _message = 'report_done');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.pal.bgBottom,
    appBar: AppBar(title: Text(tr(context, 'privacy_tools'))),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        GlassCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AnimIcon(AI.shield, size: 38, loop: true),
              const SizedBox(height: 16),
              Text(
                tr(context, 'backup_secure'),
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(context, 'backup_warning'),
                style: TextStyle(color: context.pal.muted, height: 1.5),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _password,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: tr(context, 'backup_password'),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy ? null : () => _crypt(false),
                icon: AnimIcon(AI.backup, loop: _busy),
                label: Text(tr(context, 'backup_encrypt')),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _backup,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: tr(context, 'backup_text'),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _crypt(true),
                icon: const AnimIcon(AI.restore),
                label: Text(tr(context, 'backup_decrypt')),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: _report,
          icon: const AnimIcon(AI.file),
          label: Text(tr(context, 'safe_report')),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () async {
            try {
              await context.read<VpnController>().disconnect(
                clearJournal: true,
              );
            } catch (_) {
              if (mounted) setState(() => _message = 'diagnose_failed');
            }
          },
          icon: const AnimIcon(AI.power),
          label: Text(tr(context, 'panic')),
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Semantics(
              liveRegion: true,
              child: Text(
                tr(context, _message!),
                style: TextStyle(color: context.accent),
              ),
            ),
          ),
      ],
    ),
  );
}
