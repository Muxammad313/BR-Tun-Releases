import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../vpn/controller.dart';
import '../../vpn/engine.dart';
import '../fx/anim_icon.dart';
import 'animated_stopwatch.dart';
import 'connection_action.dart';
import 'glass_card.dart';

/// Пилюля статуса сверху экранов «Подписки» и «Конфиги»: «Готово к подключению» / таймер. Нажатие включает VPN.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final on = c.status == VpnStatus.connected;
    final text = switch (c.status) {
      VpnStatus.connected => tr(context, 'connected'),
      VpnStatus.connecting => tr(context, 'connecting'),
      VpnStatus.disconnecting => tr(context, 'disconnecting'),
      VpnStatus.reconnecting => tr(context, 'reconnecting'),
      VpnStatus.disconnected => tr(context, 'ready'),
    };
    return Center(
      child: Pressable(
        kind: PressKind.pop,
        onTap: () => requestVpnToggle(context),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: on
                  ? [
                      Color.lerp(context.pal.good, Colors.white, .3)!,
                      context.pal.good,
                    ]
                  : [
                      Color.lerp(context.accent, Colors.white, .35)!,
                      context.accent,
                      Color.lerp(context.accent, Colors.black, .25)!,
                    ],
            ),
            boxShadow: [
              BoxShadow(
                color: (on ? context.pal.good : context.accent).withOpacity(
                  .35,
                ),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimIcon(
                AI.power,
                size: 22,
                color: on ? Colors.black87 : context.onAccent,
                loop:
                    c.status == VpnStatus.connecting ||
                    c.status == VpnStatus.reconnecting,
              ),
              const SizedBox(width: 10),
              if (on)
                AnimatedStopwatch(elapsed: c.uptime, compact: true)
              else
                Flexible(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: on ? Colors.black87 : context.onAccent,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
