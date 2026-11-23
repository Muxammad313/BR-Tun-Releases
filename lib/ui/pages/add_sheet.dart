import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/sub_parser.dart';
import '../fx/anim_icon.dart';
import '../widgets/glass_card.dart';
import '../widgets/helpers.dart';
import 'manual_sheet.dart';
import '../widgets/import_mark.dart';
import 'qr_scan_page.dart';

Future<void> showAddSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddSheet(parent: context),
  );
}

const _chips = <(String, String)>[
  ('VLESS', 'vless'),
  ('VMESS', 'vmess'),
  ('TROJAN', 'trojan'),
  ('SS', 'ss'),
  ('HYSTERIA2', 'hysteria2'),
  ('TUIC', 'tuic'),
  ('ANYTLS', 'anytls'),
  ('WIREGUARD', 'wireguard'),
  ('SOCKS', 'socks'),
];

class _AddSheet extends StatefulWidget {
  const _AddSheet({required this.parent});
  final BuildContext parent; // контекст экрана, из которого открыли окно

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final _ctl = TextEditingController();
  final _name = TextEditingController();
  bool _fromClipboard = false;
  bool _nameTouched = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctl.addListener(_onChanged);
    _autoPaste();
  }

  @override
  void dispose() {
    _ctl.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Если в буфере уже лежит ссылка или конфиг — подставляем сами (как в V2Pro).
  Future<void> _autoPaste() async {
    try {
      final d = await Clipboard.getData(Clipboard.kTextPlain);
      final t = d?.text?.trim() ?? '';
      if (t.isNotEmpty &&
          detectInput(t) != InputKind.unknown &&
          mounted &&
          _ctl.text.isEmpty) {
        setState(() {
          _ctl.text = t;
          _fromClipboard = true;
        });
      }
    } catch (_) {}
  }

  void _onChanged() {
    if (!_nameTouched) {
      final t = _ctl.text.trim();
      if (detectInput(t) == InputKind.subscription) {
        _name.text = Uri.tryParse(t)?.host ?? '';
      } else if (detectInput(t) == InputKind.config) {
        _name.text = parseLink(extractLinks(t).first)?.name ?? '';
      } else {
        _name.text = '';
      }
    }
    setState(() => _error = null);
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final n = await context.read<VpnController>().addInput(
        _ctl.text,
        name: _name.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'added_n').replaceAll('{n}', '$n'))),
      );
    } on SubException catch (e) {
      if (mounted) setState(() => _error = errText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _qr() async {
    final v = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScanPage()),
    );
    if (v != null && mounted)
      setState(() {
        _ctl.text = v;
        _fromClipboard = false;
      });
  }

  Future<void> _file() async {
    final r = await FilePicker.platform.pickFiles(withData: true);
    final bytes = r?.files.single.bytes;
    if (bytes != null && mounted)
      setState(() {
        _ctl.text = utf8.decode(bytes, allowMalformed: true).trim();
        _fromClipboard = false;
      });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final kind = detectInput(_ctl.text);
    final kindText = switch (kind) {
      InputKind.subscription => tr(context, 'kind_sub'),
      InputKind.config => tr(context, 'kind_config'),
      InputKind.configs => tr(context, 'kind_configs'),
      InputKind.unknown => tr(context, 'kind_unknown'),
      InputKind.empty => '',
    };
    final mobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    Widget action(AI i, String t, VoidCallback f) => Expanded(
      child: Material(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                AnimIcon(i, size: 26, color: p.text),
                const SizedBox(height: 6),
                Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );

    return Container(
      margin: const EdgeInsets.all(12),
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + bottom),
      decoration: BoxDecoration(
        color: Color.alphaBlend(p.card, p.bgBottom),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.cardBorder),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: p.muted.withOpacity(0.5),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            const ImportMark(size: 68),
            const SizedBox(height: 8),
            Text(
              tr(context, 'add_title'),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              tr(context, 'add_sub'),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 15),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctl,
              minLines: 3,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: tr(context, 'add_hint'),
                filled: true,
                fillColor: p.card,
                suffixIcon: _ctl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const AnimIcon(AI.close, size: 22, active: true),
                        onPressed: () => setState(() {
                          _ctl.clear();
                          _fromClipboard = false;
                        }),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: p.cardBorder),
                ),
              ),
            ),
            if (kindText.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 0, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimIcon(
                        kind == InputKind.unknown ? AI.info : AI.check,
                        key: ValueKey(kind),
                        size: 22,
                        color: kind == InputKind.unknown
                            ? p.warn
                            : context.accent,
                        active: true,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        kindText,
                        style: TextStyle(
                          color: kind == InputKind.unknown
                              ? p.warn
                              : context.accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_fromClipboard)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 0, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimIcon(AI.copy, size: 16, color: p.muted, active: true),
                      const SizedBox(width: 8),
                      Text(
                        tr(context, 'from_clipboard'),
                        style: TextStyle(color: p.muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              onChanged: (_) => _nameTouched = true,
              decoration: InputDecoration(
                labelText: tr(context, 'name'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr(context, 'add_also'),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 14),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, kindId) in _chips)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: protoColor(
                        kindId,
                        light: Theme.of(context).brightness == Brightness.light,
                      ).withOpacity(0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: protoColor(
                          kindId,
                          light:
                              Theme.of(context).brightness == Brightness.light,
                        ),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.bad, fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'Если провайдер требует привязку устройства, BR Tun передаёт постоянный случайный ID установки. Он может занять один слот подписки.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            MetalButton(
              text: tr(context, 'add'),
              icon: AI.plus,
              loading: _busy,
              height: 58,
              fontSize: 18,
              onPressed: kind == InputKind.empty ? null : _submit,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (mobile) ...[
                  action(AI.qr, 'QR', _qr),
                  const SizedBox(width: 10),
                ],
                action(AI.file, tr(context, 'file'), _file),
                const SizedBox(width: 10),
                action(AI.sliders, tr(context, 'manual'), () {
                  Navigator.pop(context);
                  showManualSheet(widget.parent);
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
