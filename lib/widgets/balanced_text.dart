import 'package:flutter/material.dart';

/// Centred text whose lines come out about equally long, instead of a full
/// line followed by one or two left-over words.
class BalancedText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final TextDirection textDirection;
  const BalancedText(this.text, {super.key, required this.style, this.textDirection = TextDirection.ltr});

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final full = DefaultTextStyle.of(context).style.merge(style);
    return LayoutBuilder(
      builder: (context, box) {
        final p = TextPainter(
          text: TextSpan(text: text, style: full),
          textDirection: textDirection,
          textAlign: TextAlign.center,
          textScaler: scaler,
        );
        double heightAt(double w) => (p..layout(maxWidth: w)).height;
        var high = box.maxWidth;
        if (high.isFinite) {
          // The narrowest width that needs no extra line.
          final target = heightAt(high);
          var low = high / 2;
          if (p.computeLineMetrics().length > 1) {
            while (high - low > 4) {
              final mid = (low + high) / 2;
              heightAt(mid) > target ? low = mid : high = mid;
            }
          }
        }
        p.dispose();
        return Center(
          heightFactor: 1,
          child: SizedBox(
            width: high.isFinite ? high.ceilToDouble().clamp(0, box.maxWidth) : null,
            child: Text(text, textAlign: TextAlign.center, textDirection: textDirection, style: style),
          ),
        );
      },
    );
  }
}
