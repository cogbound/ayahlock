import 'package:flutter/material.dart';

import '../theme.dart';

/// A white rounded card with the app's soft shadow. Tappable when [onTap] is set.
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), boxShadow: cardShadow),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: onTap == null
              ? Padding(padding: padding, child: child)
              : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// The small rounded square behind an icon.
class IconChip extends StatelessWidget {
  final IconData icon;
  final double size;
  const IconChip(this.icon, {super.key, this.size = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(size * 0.31)),
        child: Icon(icon, size: size * 0.5, color: C.green),
      );
}

/// A ring that fills up as [value] goes from 0 to 1, with something inside.
class ProgressRing extends StatelessWidget {
  final double value, size, stroke;
  final Widget child;
  const ProgressRing({super.key, required this.value, required this.size, required this.stroke, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.all(stroke / 2),
              child: CircularProgressIndicator(
                value: value.clamp(0.0, 1.0),
                strokeWidth: stroke,
                strokeCap: StrokeCap.round,
                color: C.green,
                backgroundColor: const Color(0xFFDCEBE5),
              ),
            ),
            Center(child: child),
          ],
        ),
      );
}

/// A row of filter buttons that scrolls sideways.
class ChipRow extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  const ChipRow({super.key, required this.labels, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(labels[i]),
                  selected: i == selected,
                  onSelected: (_) => onSelected(i),
                  showCheckmark: false,
                  shape: const StadiumBorder(side: BorderSide(color: Colors.transparent)),
                  side: BorderSide.none,
                  backgroundColor: Colors.white,
                  selectedColor: C.green,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  labelStyle: TextStyle(
                    fontFamily: appFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: i == selected ? Colors.white : C.ink,
                  ),
                ),
              ),
          ],
        ),
      );
}

/// The green bar on top of a page opened from a tab.
AppBar greenBar(String title, {List<Widget>? actions}) => AppBar(
      title: Text(title, style: const TextStyle(fontFamily: appFont, fontSize: 21, fontWeight: FontWeight.w600)),
      foregroundColor: Colors.white,
      backgroundColor: C.green,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(24))),
      actions: actions,
    );
