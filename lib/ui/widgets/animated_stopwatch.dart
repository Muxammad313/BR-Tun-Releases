import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../fx/fx.dart';

/// Local monotonic clock: network polling cannot make seconds stall or repeat.
class AnimatedStopwatch extends StatefulWidget {
  const AnimatedStopwatch({
    super.key,
    required this.elapsed,
    this.compact = false,
  });
  final Duration elapsed;
  final bool compact;
  @override
  State<AnimatedStopwatch> createState() => _AnimatedStopwatchState();
}

class _AnimatedStopwatchState extends State<AnimatedStopwatch> {
  final _clock = Stopwatch();
  late Duration _base;
  late Timer _tick;
  int _seconds = 0;
  @override
  void initState() {
    super.initState();
    _base = widget.elapsed;
    _seconds = _base.inSeconds;
    _clock.start();
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final next = (_base + _clock.elapsed).inSeconds;
      if (next != _seconds && mounted) setState(() => _seconds = next);
    });
  }

  @override
  void didUpdateWidget(AnimatedStopwatch old) {
    super.didUpdateWidget(old);
    final current = _base + _clock.elapsed;
    if ((widget.elapsed - current).inMilliseconds.abs() > 2500) {
      _base = widget.elapsed;
      _clock.reset();
      _seconds = _base.inSeconds;
    }
  }

  @override
  void dispose() {
    _tick.cancel();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = Duration(seconds: _seconds);
    final text =
        '${elapsed.inHours.toString().padLeft(2, '0')}:${(elapsed.inMinutes % 60).toString().padLeft(2, '0')}:${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
    final enabled = fxEnabled(context),
        style = TextStyle(
          fontFeatures: const [FontFeature.tabularFigures()],
          fontWeight: FontWeight.w600,
          fontSize: widget.compact ? 13 : 17,
          color: context.pal.text,
        );
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < text.length; i++)
              ClipRect(
                child: SizedBox(
                  width:
                      MediaQuery.textScalerOf(context).scale(style.fontSize!) *
                      (text[i] == ':' ? .35 : .63),
                  height:
                      MediaQuery.textScalerOf(context).scale(style.fontSize!) *
                      1.5,
                  child: AnimatedSwitcher(
                    duration: Duration(milliseconds: enabled ? 280 : 0),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position:
                            Tween(
                              begin: const Offset(0, .4),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: a,
                                curve: Curves.easeOutCubic,
                              ),
                            ),
                        child: child,
                      ),
                    ),
                    child: Text(
                      text[i],
                      key: ValueKey('$i-${text[i]}'),
                      style: style,
                      textAlign: TextAlign.center,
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
