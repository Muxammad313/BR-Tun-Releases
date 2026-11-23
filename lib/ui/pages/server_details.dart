import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n.dart';
import '../../vpn/controller.dart';
import '../../vpn/models.dart';
import '../fx/anim_icon.dart';
import 'settings_page.dart';

Future<void> showServerDetails(
  BuildContext context,
  ServerNode node, {
  required bool isConfig,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _Details(node: node, isConfig: isConfig),
);

class _Details extends StatefulWidget {
  const _Details({required this.node, required this.isConfig});
  final ServerNode node;
  final bool isConfig;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  late final _source = TextEditingController(text: widget.node.link);
  bool _busy = false, _editing = false;
  String? _error;
  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(widget.node.link);
    final values = <String, String>{
      'server_protocol': widget.node.protocol,
      'server_address': '${widget.node.host}:${widget.node.port}',
      if (uri?.queryParameters['sni'] case final String value)
        'server_sni': value,
      if (uri?.queryParameters['type'] case final String value)
        'server_transport': value,
      if (uri?.queryParameters['security'] case final String value)
        'server_security': value,
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        20,
        22,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.node.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 18),
            for (final entry in values.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, entry.key),
                      style: const TextStyle(fontSize: 12),
                    ),
                    SelectableText(entry.value),
                  ],
                ),
              ),
            TextButton.icon(
              icon: const AnimIcon(AI.sliders),
              label: Text(tr(context, 'server_connection_settings')),
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: Text(tr(context, 'settings'))),
                      body: const SettingsPage(),
                    ),
                  ),
                );
              },
            ),
            TextButton.icon(
              icon: const AnimIcon(AI.sliders),
              label: Text(
                tr(
                  context,
                  widget.isConfig ? 'server_edit' : 'server_copy_edit',
                ),
              ),
              onPressed: () => setState(() => _editing = !_editing),
            ),
            if (_editing) ...[
              Text(
                tr(
                  context,
                  widget.isConfig ? 'server_edit_note' : 'server_copy_note',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _source,
                minLines: 3,
                maxLines: 7,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: tr(context, 'server_source'),
                ),
              ),
              if (_error != null) Text(_error!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        try {
                          final c = context.read<VpnController>();
                          if (widget.isConfig) {
                            await c.updateConfig(widget.node, _source.text);
                          } else {
                            await c.addInput(_source.text);
                          }
                          if (context.mounted) Navigator.pop(context);
                        } catch (e) {
                          if (mounted)
                            setState(() => _error = errText(context, e));
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
                child: Text(tr(context, 'save')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
