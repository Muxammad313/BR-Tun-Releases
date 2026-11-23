import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../auth/session.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../widgets/glass_card.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController _url;
  final _code = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = context.read<SessionStore>();
    _url = TextEditingController(
      text: s.baseUrl.isNotEmpty ? s.baseUrl : SessionStore.defaultBase,
    );
  }

  @override
  void dispose() {
    _url.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = context.read<SessionStore>();
    final url = _url.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'err_url');
      return;
    }
    setState(() => _error = null);
    try {
      await session.login(url, _code.text);
    } on ApiException catch (e) {
      setState(
        () => _error = switch (e.code) {
          'bad_code' => 'err_code',
          'network' => 'err_net',
          'disabled' => 'err_off',
          _ => 'err_other',
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final busy = context.select<SessionStore, bool>((s) => s.busy);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Appear(
                    index: 0,
                    child: Column(
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                context.accent,
                                Color.lerp(context.accent, Colors.white, 0.3)!,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: context.accent.withOpacity(0.5),
                                blurRadius: 34,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.shield_rounded,
                            color: Colors.white,
                            size: 44,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          tr(context, 'login_title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr(context, 'login_sub'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.muted, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  Appear(
                    index: 1,
                    child: GlassCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _url,
                            keyboardType: TextInputType.url,
                            autocorrect: false,
                            decoration: InputDecoration(
                              labelText: tr(context, 'login_server'),
                              hintText: tr(context, 'login_server_hint'),
                              prefixIcon: const Icon(Icons.dns_rounded),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _code,
                            textCapitalization: TextCapitalization.characters,
                            autocorrect: false,
                            onSubmitted: (_) => _submit(),
                            style: const TextStyle(
                              fontSize: 22,
                              letterSpacing: 3,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: InputDecoration(
                              labelText: tr(context, 'login_code'),
                              hintText: 'BR-XXXXXX',
                              prefixIcon: const Icon(Icons.vpn_key_rounded),
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            child: _error == null
                                ? const SizedBox(width: double.infinity)
                                : Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      tr(context, _error!),
                                      style: TextStyle(
                                        color: p.bad,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: busy ? null : _submit,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: busy
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    tr(context, 'login_btn'),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Appear(
                    index: 2,
                    child: TextButton(
                      onPressed: busy
                          ? null
                          : context.read<SessionStore>().startDemo,
                      child: Text(tr(context, 'login_demo')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
