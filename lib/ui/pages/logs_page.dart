import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/models.dart';
import '../fx/anim_icon.dart';
import '../widgets/helpers.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  String _source = 'all'; // all | app | core
  String _level =
      'info'; // порог: info = всё, warn = предупреждения и ошибки, error = только ошибки
  List<LogLine>? _frozen; // при паузе показываем снимок

  int _rank(String l) => l == 'error' ? 2 : (l == 'warn' ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final s = context.watch<SettingsStore>();
    final p = context.pal;
    final base = _frozen ?? c.logs;
    final lines = base
        .where(
          (l) =>
              (_source == 'all' || l.source == _source) &&
              _rank(l.level) >= _rank(_level == 'info' ? 'info' : _level),
        )
        .toList()
        .reversed
        .toList();
    Color colorOf(String lv) =>
        lv == 'error' ? p.bad : (lv == 'warn' ? p.warn : p.muted);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.cardBorder),
            ),
            child: Row(
              children: [
                AnimIcon(
                  AI.search,
                  size: 26,
                  color: context.accent,
                  loop: true,
                  duration: const Duration(seconds: 4),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, 'verbose'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        tr(context, 'verbose_d'),
                        style: TextStyle(color: p.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: s.verbose,
                  onChanged: (v) => s.toggle('verbose', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Seg(
            value: _source,
            items: [
              ('all', tr(context, 'all')),
              ('app', tr(context, 'src_app')),
              ('core', tr(context, 'src_core')),
            ],
            onChanged: (v) => setState(() => _source = v),
          ),
          const SizedBox(height: 10),
          _Seg(
            value: _level,
            items: [
              ('error', tr(context, 'lv_error')),
              ('warn', tr(context, 'lv_warn')),
              ('info', tr(context, 'lv_info')),
            ],
            onChanged: (v) => setState(() => _level = v),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: p.cardBorder),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
                    child: Row(
                      children: [
                        Text(
                          '${lines.length}',
                          style: TextStyle(color: p.muted, fontSize: 16),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => setState(
                            () => _frozen = _frozen == null
                                ? List.of(c.logs)
                                : null,
                          ),
                          icon: AnimIcon(
                            _frozen == null ? AI.pause : AI.play,
                            color: p.text,
                            replayKey: _frozen == null,
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(
                                text: lines.reversed
                                    .map(
                                      (l) =>
                                          '${two(l.time.hour)}:${two(l.time.minute)}:${two(l.time.second)} ${l.source} ${l.message}',
                                    )
                                    .join('\n'),
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(tr(context, 'copied'))),
                            );
                          },
                          icon: AnimIcon(
                            AI.copy,
                            color: p.text,
                            replayKey: lines.length,
                          ),
                        ),
                        IconButton(
                          tooltip: tr(context, 'clear'),
                          onPressed: () {
                            setState(() => _frozen = null);
                            c.clearLogs();
                          },
                          icon: AnimIcon(AI.trash, color: p.text),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: p.cardBorder),
                  Expanded(
                    child: lines.isEmpty
                        ? Center(
                            child: Text(
                              tr(context, 'logs_empty'),
                              style: TextStyle(color: p.muted),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: lines.length,
                            itemBuilder: (_, i) {
                              final l = lines[i];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text:
                                            '${two(l.time.hour)}:${two(l.time.minute)}:${two(l.time.second)} ${l.source}  ',
                                        style: TextStyle(
                                          color: p.muted,
                                          fontFamily: 'monospace',
                                          fontSize: 13,
                                        ),
                                      ),
                                      TextSpan(
                                        text: l.message,
                                        style: TextStyle(
                                          color: colorOf(l.level),
                                          fontFamily: 'monospace',
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Сегментный переключатель в стиле V2Pro.
class _Seg extends StatelessWidget {
  const _Seg({
    required this.value,
    required this.items,
    required this.onChanged,
  });
  final String value;
  final List<(String, String)> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            for (final (id, name) in items)
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: value == id ? context.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: value == id
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: value == id ? context.onAccent : p.muted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
