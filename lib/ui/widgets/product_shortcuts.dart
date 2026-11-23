import 'package:flutter/material.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../fx/anim_icon.dart';
import '../fx/fx.dart';
import '../pages/quality_page.dart';
import '../pages/privacy_page.dart';
import '../pages/help_page.dart';
import 'glass_card.dart';

class ProductShortcuts extends StatelessWidget {
  const ProductShortcuts({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth >= 550
          ? (box.maxWidth - 12) / 2
          : box.maxWidth;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final entry in <(String, AI, Widget)>[
            ('quality', AI.signal, const QualityPage()),
            ('privacy_tools', AI.shield, const PrivacyPage()),
            ('help_center', AI.chat, const HelpPage()),
          ])
            SizedBox(
              width: width,
              child: Pressable(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => entry.$3),
                ),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 18,
                  ),
                  child: Row(
                    children: [
                      AnimIcon(entry.$2, size: 25, loop: true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr(context, entry.$1),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: context.pal.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
