import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/sub_parser.dart';

Future<void> showManualSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _ManualSheet(),
  );
}

class _ManualSheet extends StatefulWidget {
  const _ManualSheet();

  @override
  State<_ManualSheet> createState() => _ManualSheetState();
}

class _ManualSheetState extends State<_ManualSheet> {
  static const _protos = ['vless', 'vmess', 'trojan', 'ss'];
  String _proto = 'vless';
  String _security = 'tls';
  String _net = 'tcp';
  String _method = 'aes-256-gcm';
  final _name = TextEditingController();
  final _host = TextEditingController();
  final _port = TextEditingController(text: '443');
  final _id = TextEditingController(); // UUID или пароль
  final _flow = TextEditingController();
  final _sni = TextEditingController();
  final _path = TextEditingController();
  final _pbk = TextEditingController();
  final _sid = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _host,
      _port,
      _id,
      _flow,
      _sni,
      _path,
      _pbk,
      _sid,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _q(Map<String, String> m) => m.entries
      .where((e) => e.value.isNotEmpty)
      .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');

  String _build() {
    final host = _host.text.trim();
    final port = _port.text.trim();
    final id = _id.text.trim();
    final name = _name.text.trim();
    final tag = name.isEmpty ? '' : '#${Uri.encodeComponent(name)}';
    final sec = _proto == 'vless' || _proto == 'trojan'
        ? _security
        : (_security == 'tls' ? 'tls' : 'none');
    switch (_proto) {
      case 'vless':
        final q = _q({
          'encryption': 'none',
          'security': sec,
          'type': _net,
          'flow': _flow.text.trim(),
          'sni': _sni.text.trim(),
          'path': _path.text.trim(),
          if (sec == 'reality') ...{
            'pbk': _pbk.text.trim(),
            'sid': _sid.text.trim(),
            'fp': 'chrome',
          },
          if (sec == 'tls') 'fp': 'chrome',
        });
        return 'vless://$id@$host:$port?$q$tag';
      case 'vmess':
        final j = jsonEncode({
          'v': '2',
          'ps': name,
          'add': host,
          'port': port,
          'id': id,
          'aid': '0',
          'scy': 'auto',
          'net': _net,
          'type': 'none',
          'host': _sni.text.trim(),
          'path': _path.text.trim(),
          'tls': sec == 'tls' ? 'tls' : '',
          'sni': _sni.text.trim(),
        });
        return 'vmess://${base64.encode(utf8.encode(j))}';
      case 'trojan':
        final q = _q({
          'security': sec,
          'type': _net,
          'sni': _sni.text.trim(),
          'path': _path.text.trim(),
        });
        return 'trojan://${Uri.encodeComponent(id)}@$host:$port?$q$tag';
      default:
        final cred = base64Url
            .encode(utf8.encode('$_method:$id'))
            .replaceAll('=', '');
        return 'ss://$cred@$host:$port$tag';
    }
  }

  Future<void> _save() async {
    if (_host.text.trim().isEmpty ||
        _id.text.trim().isEmpty ||
        int.tryParse(_port.text.trim()) == null) {
      setState(() => _error = tr(context, 'manual_required'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<VpnController>().addInput(_build(), name: _name.text);
      if (mounted) Navigator.pop(context);
    } on SubException catch (e) {
      setState(() => _error = errText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    bool numeric = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: context.pal.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  Widget _chips(List<String> items, String value, ValueChanged<String> on) =>
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final i in items)
            ChoiceChip(
              label: Text(i.toUpperCase()),
              selected: value == i,
              onSelected: (_) => setState(() => on(i)),
            ),
        ],
      );

  Widget _section(String title, Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.pal.card.withOpacity(0.5),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: context.pal.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final isVless = _proto == 'vless';
    final secOptions = isVless ? ['none', 'tls', 'reality'] : ['none', 'tls'];
    if (!secOptions.contains(_security)) _security = secOptions.first;
    return Container(
      margin: const EdgeInsets.all(12),
      padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + bottom),
      decoration: BoxDecoration(
        color: Color.alphaBlend(p.card, p.bgBottom),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _chips(_protos, _proto, (v) => _proto = v),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _section(
                    tr(context, 'server'),
                    Column(
                      children: [
                        _field(_name, tr(context, 'name')),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: _field(_host, tr(context, 'address')),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: _field(
                                _port,
                                tr(context, 'port'),
                                numeric: true,
                              ),
                            ),
                          ],
                        ),
                        _field(
                          _id,
                          _proto == 'vless' || _proto == 'vmess'
                              ? 'UUID'
                              : tr(context, 'password'),
                        ),
                        if (isVless) _field(_flow, 'Flow'),
                        if (_proto == 'ss')
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _chips(
                              const [
                                'aes-256-gcm',
                                'chacha20-ietf-poly1305',
                                'aes-128-gcm',
                              ],
                              _method,
                              (v) => _method = v,
                            ),
                          ),
                      ],
                    ),
                  ),
                  _section(
                    tr(context, 'security'),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _chips(secOptions, _security, (v) => _security = v),
                        if (_security != 'none') ...[
                          const SizedBox(height: 10),
                          _field(_sni, 'SNI'),
                        ],
                        if (_security == 'reality') ...[
                          _field(_pbk, 'Public key (pbk)'),
                          _field(_sid, 'Short ID (sid)'),
                        ],
                      ],
                    ),
                  ),
                  _section(
                    tr(context, 'transport'),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _chips(
                          const ['tcp', 'ws', 'grpc'],
                          _net,
                          (v) => _net = v,
                        ),
                        if (_net != 'tcp') ...[
                          const SizedBox(height: 10),
                          _field(
                            _path,
                            _net == 'grpc' ? 'Service name' : 'Path',
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: TextStyle(color: p.bad)),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(tr(context, 'cancel')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(tr(context, 'save')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
