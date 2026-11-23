import 'dart:async';
import '../../core/runtime_mode.dart';
import '../../demo/demo_runtime.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/shop_client.dart';
import '../../vpn/sub_parser.dart';
import '../fx/anim_icon.dart';
import '../widgets/brand_mark.dart';
import '../widgets/glass_card.dart';

class ShopPage extends StatefulWidget {
  const ShopPage({super.key, this.client});
  final ShopClient? client;
  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  late final ShopClient _client =
      widget.client ?? (kDemoMode ? ShowcaseShopClient() : ShopClient());
  final _service = TextEditingController(), _promo = TextEditingController();
  Map<String, dynamic>? _config, _account, _order;
  String? _selected, _method, _error;
  bool _loading = true, _busy = false, _checking = false;
  Timer? _timer;
  Timer? _configTimer;
  final Set<String> _imported = {};
  @override
  void initState() {
    super.initState();
    _load();
    _configTimer = Timer.periodic(const Duration(hours: 3), (_) {
      if (mounted && !_busy && _order == null) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _configTimer?.cancel();
    _service.dispose();
    _promo.dispose();
    super.dispose();
  }

  String text(String key) => tr(context, key);
  String error(Object value) {
    final code = value is ShopException ? value.code : 'network';
    final key = 'shop_error_$code';
    final translated = text(key);
    return translated == key ? text('shop_error_network') : translated;
  }

  Future<void> _load([String? address]) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _client.setup(address);
      final prefs = await SharedPreferences.getInstance();
      try {
        final cache =
            jsonDecode(prefs.getString('shop_config_cache') ?? '{}') as Map;
        if (cache['base'] == _client.base && cache['value'] is Map && mounted) {
          setState(
            () => _config = Map<String, dynamic>.from(cache['value'] as Map),
          );
        }
      } catch (_) {}
      await _client.call('/api/app/register', body: {});
      final result = await Future.wait([
        _client.call('/api/app/config'),
        _client.call('/api/app/me'),
      ]);
      if (!mounted) return;
      await prefs.setString(
        'shop_config_cache',
        jsonEncode({'base': _client.base, 'value': result[0]}),
      );
      if (!mounted) return;
      setState(() {
        _config = result[0];
        _account = result[1];
        final plans = _config!['plans'] as List;
        final methods = _config!['methods'] as List;
        if (!plans.any((p) => p['id'] == _selected))
          _selected = plans.isEmpty ? null : plans.first['id'] as String;
        if (!methods.any((m) => m['id'] == _method))
          _method = methods.isEmpty
              ? null
              : (methods.firstWhere(
                      (m) => m['id'] != 'balance',
                      orElse: () => methods.first,
                    )['id']
                    as String);
      });
      final orders = (_account!['orders'] as List?) ?? [];
      if (orders.isNotEmpty &&
          [
            'pending',
            'paid',
            'provisioning',
            'creating',
          ].contains(orders.first['status']))
        _watch(Map<String, dynamic>.from(orders.first as Map));
    } catch (e) {
      if (mounted) setState(() => _error = error(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _watch(Map<String, dynamic> order) {
    if (!mounted) return;
    setState(() => _order = order);
    _timer?.cancel();
    if ([
      'pending',
      'paid',
      'provisioning',
      'creating',
    ].contains(order['status']))
      _timer = Timer.periodic(const Duration(seconds: 4), (_) => _check());
  }

  Future<void> _buy() async {
    if (_busy || _selected == null || _method == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final plan =
          (_config!['plans'] as List).firstWhere((p) => p['id'] == _selected)
              as Map;
      final prefs = await SharedPreferences.getInstance();
      var key = ShopClient.newSecret();
      try {
        final cached = Map<String, dynamic>.from(
          (prefs.getString('shop_retry') == null
                  ? {}
                  : jsonDecode(prefs.getString('shop_retry')!))
              as Map,
        );
        if (cached['base'] == _client.base &&
            cached['plan'] == _selected &&
            cached['method'] == _method)
          key = cached['key'] as String;
      } catch (_) {}
      await prefs.setString(
        'shop_retry',
        jsonEncode({
          'base': _client.base,
          'plan': _selected,
          'method': _method,
          'key': key,
        }),
      );
      final result = await _client.call(
        '/api/app/order',
        body: {
          'plan_id': _selected,
          'method': _method,
          'shown_price': plan['price'],
        },
        idempotency: key,
      );
      await prefs.remove('shop_retry');
      _watch(result);
      if (result['status'] == 'active') await _import(result);
    } catch (e) {
      if (mounted) setState(() => _error = error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    if (_checking || _order == null || !mounted) return;
    _checking = true;
    try {
      final result = await _client.call(
        '/api/app/order/${_order!['id']}/check',
        body: {},
      );
      if (!mounted) return;
      setState(() => _order = result);
      if (![
        'pending',
        'paid',
        'provisioning',
        'creating',
      ].contains(result['status'])) {
        _timer?.cancel();
        if (result['status'] == 'active') await _import(result);
        final account = await _client.call('/api/app/me');
        if (mounted) setState(() => _account = account);
      }
    } catch (e) {
      if (mounted) setState(() => _error = error(e));
    } finally {
      _checking = false;
    }
  }

  Future<void> _import(Map<String, dynamic> order) async {
    final url = order['subscription_url'] as String?;
    if (url == null || _imported.contains(order['id']) || !mounted) return;
    _imported.add(order['id'] as String);
    try {
      await context.read<VpnController>().addInput(url);
    } on SubException catch (e) {
      if (e.code != 'dup') {
        _imported.remove(order['id']);
        rethrow;
      }
    }
    if (mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(text('shop_imported'))));
  }

  Future<void> _open(String? url) async {
    final uri = Uri.tryParse(url ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _trial() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await _client.call('/api/app/trial', body: {});
      _watch(result);
      if (result['status'] == 'active') await _import(result);
    } catch (e) {
      if (mounted) setState(() => _error = error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyPromo() async {
    if (_busy || _promo.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final result = await _client.call(
        '/api/app/promo',
        body: {'code': _promo.text.trim()},
      );
      if (result['ok'] != true) throw const ShopException('promo_invalid');
      final account = await _client.call('/api/app/me');
      if (mounted) setState(() => _account = account);
    } catch (e) {
      if (mounted) setState(() => _error = error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recovery() async {
    try {
      final secret = await _client.recovery();
      if (!mounted) return;
      final qr = Uri(
        scheme: 'brtun-recovery',
        host: 'v1',
        queryParameters: {'service': _client.base, 'key': secret},
      ).toString();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr(ctx, 'shop_recovery')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr(ctx, 'shop_recovery_warning')),
                const SizedBox(height: 16),
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(8),
                  child: QrImageView(data: qr, size: 190),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  secret,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: secret)),
              child: Text(tr(ctx, 'copy')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'done')),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = error(e));
    }
  }

  Future<void> _restore() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'shop_restore')),
        content: TextField(
          controller: controller,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: tr(ctx, 'shop_recovery')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(tr(ctx, 'shop_restore')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    try {
      var key = value;
      final uri = Uri.tryParse(value);
      if (uri?.scheme == 'brtun-recovery') {
        if (uri!.queryParameters['service'] != _client.base)
          throw const ShopException('invalid_recovery');
        key = uri.queryParameters['key'] ?? '';
      }
      await _client.restore(key);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = error(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final plans = (_config?['plans'] as List?) ?? [];
    final methods = (_config?['methods'] as List?) ?? [];
    Widget label(String value) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Text(
        value,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
    );
    final progress =
        _order != null &&
        [
          'pending',
          'paid',
          'provisioning',
          'creating',
        ].contains(_order!['status']);
    return Scaffold(
      backgroundColor: context.pal.bgBottom,
      appBar: AppBar(title: Text(text('buy'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.sizeOf(context).width < 900 ? 130 : 40,
        ),
        children: [
          FxIn(
            kind: FxKind.fade,
            child: GlassCard(
              child: Row(
                children: [
                  const BrandMark(size: 62),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text('buy'),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          text('shop_subtitle'),
                          style: TextStyle(color: p.muted, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: FxLoader(size: 48)),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(
                _error!,
                style: TextStyle(color: p.warn, height: 1.5),
              ),
            ),
          if (!_loading && _config == null) ...[
            const SizedBox(height: 18),
            MetalButton(
              text: text('shop_telegram'),
              onPressed: () => _open('https://t.me/brovpnx_bot'),
            ),
            const SizedBox(height: 12),
            Text(text('shop_telegram_note'), style: TextStyle(color: p.muted)),
            if (kDebugMode) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _service,
                decoration: InputDecoration(labelText: text('shop_service')),
              ),
              const SizedBox(height: 12),
              MetalButton(
                text: text('shop_connect_service'),
                onPressed: () => _load(_service.text.trim()),
              ),
            ],
            TextButton(onPressed: () => _load(), child: Text(text('retry'))),
          ],
          if (_config != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(
                '${text('shop_balance')}: ${(_account?['balance'] as num? ?? 0).toStringAsFixed(2)} ₽',
                style: TextStyle(color: p.muted),
              ),
            ),
            label(text('shop_choose')),
            for (var index = 0; index < plans.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FxIn(
                  kind: FxKind.slideUpFade,
                  delay: Duration(milliseconds: index * 65),
                  child: GlassCard(
                    selected: _selected == plans[index]['id'],
                    onTap: _busy || progress
                        ? null
                        : () => setState(
                            () => _selected = plans[index]['id'] as String,
                          ),
                    child: Row(
                      children: [
                        AnimIcon(
                          _selected == plans[index]['id'] ? AI.check : AI.clock,
                          size: 30,
                          color: context.accent,
                          active: _selected == plans[index]['id'],
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${plans[index]['title']}',
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (plans[index]['days'] is num &&
                                  plans[index]['days'] > 0)
                                Text(
                                  '${((plans[index]['price'] as num) / (plans[index]['days'] as num)).toStringAsFixed(2)} ₽ ${text('shop_per_day')}',
                                  style: TextStyle(
                                    color: p.muted,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '${plans[index]['price']} ₽',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            label(text('shop_method')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final method in methods)
                  ChoiceChip(
                    label: Text(text('method_${method['id']}')),
                    selected: _method == method['id'],
                    onSelected: _busy || progress
                        ? null
                        : (_) =>
                              setState(() => _method = method['id'] as String),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (_order == null)
              MetalButton(
                text: text('shop_order'),
                icon: AI.shield,
                loading: _busy,
                onPressed: _selected != null && _method != null ? _buy : null,
              ),
            if (_order != null) ...[
              const SizedBox(height: 8),
              GlassCard(
                child: Column(
                  children: [
                    if (_order!['status'] == 'active')
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          FxStatus(
                            key: ValueKey('confetti-${_order!['id']}'),
                            kind: StatusKind.confetti,
                            color: context.accent,
                            size: 110,
                          ),
                          FxStatus(
                            key: ValueKey('check-${_order!['id']}'),
                            kind: StatusKind.check,
                            color: context.accent,
                            size: 64,
                          ),
                        ],
                      )
                    else
                      AnimIcon(
                        progress ? AI.clock : AI.info,
                        size: 44,
                        loop: progress,
                      ),
                    const SizedBox(height: 14),
                    Text(
                      text('shop_${_order!['status']}'),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (_order!['error'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          error(ShopException(_order!['error'] as String)),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.warn),
                        ),
                      ),
                    if (_order!['pay_url'] != null &&
                        _order!['status'] == 'pending') ...[
                      const SizedBox(height: 18),
                      MetalButton(
                        text: text('shop_pay'),
                        icon: AI.arrowUp,
                        onPressed: () => _open(_order!['pay_url'] as String),
                      ),
                    ],
                    if (progress)
                      TextButton(
                        onPressed: _check,
                        child: Text(text('shop_check')),
                      ),
                    if (_order!['status'] == 'active')
                      TextButton(
                        onPressed: () => _import(_order!),
                        child: Text(text('shop_import')),
                      ),
                    TextButton(
                      onPressed: () {
                        _timer?.cancel();
                        setState(() => _order = null);
                      },
                      child: Text(text(progress ? 'shop_stop' : 'shop_new')),
                    ),
                  ],
                ),
              ),
            ],
            if (_config!['trial_enabled'] == true) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _busy ? null : _trial,
                icon: const AnimIcon(AI.play),
                label: Text(text('shop_trial')),
              ),
            ],
            const SizedBox(height: 22),
            TextField(
              controller: _promo,
              maxLength: 64,
              decoration: InputDecoration(
                labelText: text('shop_promo'),
                suffixIcon: IconButton(
                  onPressed: _busy ? null : _applyPromo,
                  icon: const AnimIcon(AI.arrowUp),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _recovery,
                    child: Text(text('shop_recovery')),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: _restore,
                    child: Text(text('shop_restore')),
                  ),
                ),
              ],
            ),
            label(text('shop_history')),
            if (((_account?['orders'] as List?) ?? []).isEmpty)
              Text(text('shop_empty'), style: TextStyle(color: p.muted)),
            for (final order in ((_account?['orders'] as List?) ?? []))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: AnimIcon(
                  order['status'] == 'active' ? AI.check : AI.clock,
                ),
                title: Text('${order['title']}'),
                subtitle: Text(text('shop_${order['status']}')),
                trailing: Text('${order['price']} ₽'),
                onTap: () => _watch(Map<String, dynamic>.from(order as Map)),
              ),
            Wrap(
              spacing: 20,
              children: [
                TextButton(
                  onPressed: () => _open(_config!['terms_url'] as String?),
                  child: Text(text('shop_terms')),
                ),
                TextButton(
                  onPressed: () => _open(_config!['privacy_url'] as String?),
                  child: Text(text('shop_privacy')),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
