import 'package:flutter/material.dart';
import '../../core/l10n.dart';
import '../fx/anim_icon.dart';
import '../widgets/glass_card.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).colorScheme.surface,
    appBar: AppBar(title: Text(tr(context, 'help_center'))),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final key in [
          'connect',
          'windows',
          'buy',
          'devices',
          'ip',
          'scope',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: GlassCard(
              child: ExpansionTile(
                shape: const RoundedRectangleBorder(side: BorderSide.none),
                collapsedShape: const RoundedRectangleBorder(
                  side: BorderSide.none,
                ),
                expansionAnimationStyle: AnimationStyle(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 400),
                  reverseDuration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 350),
                  curve: Curves.easeInOutCubic,
                ),
                leading: const AnimIcon(AI.info),
                title: Text(tr(context, 'faq_${key}_q')),
                childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
                children: [
                  Text(
                    tr(context, 'faq_${key}_a'),
                    style: const TextStyle(height: 1.6),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
