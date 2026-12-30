import 'package:al_furkan/src/theme/app_motion.dart';
import 'package:flutter/material.dart';

/// Displays tabular numerals/text with a calm vertical odometer roll whenever
/// individual characters change. Automatically disables sliding when the user
/// enables reduced-motion accessibility settings.
class RollingNumberText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Duration duration;
  final bool rollUp;

  const RollingNumberText({
    super.key,
    required this.text,
    required this.style,
    this.duration = AppMotion.effectsDefault,
    this.rollUp = true,
  });

  @override
  Widget build(BuildContext context) {
    final tabularStyle = style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final effectiveDuration = AppMotion.duration(context, duration);
    if (effectiveDuration == Duration.zero) {
      return Text(text, style: tabularStyle);
    }

    final chars = text.split('');
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < chars.length; i++)
            _RollingCharSlot(
              slotKey: chars.length - i,
              char: chars[i],
              style: tabularStyle,
              duration: effectiveDuration,
              rollUp: rollUp,
            ),
        ],
      ),
    );
  }
}

class _RollingCharSlot extends StatelessWidget {
  final int slotKey;
  final String char;
  final TextStyle style;
  final Duration duration;
  final bool rollUp;

  const _RollingCharSlot({
    required this.slotKey,
    required this.char,
    required this.style,
    required this.duration,
    required this.rollUp,
  });

  @override
  Widget build(BuildContext context) {
    final isDigit = char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57;
    if (!isDigit) {
      return Text(char, style: style);
    }

    final dy = rollUp ? 0.45 : -0.45;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: AppMotion.spatialCurve,
        switchOutCurve: AppMotion.spatialExit,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            alignment: Alignment.center,
            children: [
              ...previousChildren,
              ?currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == ValueKey('$slotKey:$char');
          final slideTween = Tween<Offset>(
            begin: Offset(0, isIncoming ? dy : -dy),
            end: Offset.zero,
          );
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: slideTween.animate(animation),
              child: child,
            ),
          );
        },
        child: Text(
          char,
          key: ValueKey('$slotKey:$char'),
          style: style,
        ),
      ),
    );
  }
}
