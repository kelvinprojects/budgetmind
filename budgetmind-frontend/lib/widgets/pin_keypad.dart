import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/theme.dart';

/// A 6-digit PIN pad: filled dots on top, a 3x4 numeric keypad below.
///
/// Kept purely presentational - it reports digits upward and renders whatever
/// state the parent gives it, so the same widget serves PIN setup, PIN verify
/// and OTP entry.
class PinKeypad extends StatelessWidget {
  final int length;
  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback? onCompleted;

  /// Renders the dots in red and shakes when true.
  final bool hasError;

  /// Disables input while a request is in flight.
  final bool isBusy;

  /// Optional action in the bottom-left slot (e.g. a fingerprint button).
  final Widget? leadingAction;

  const PinKeypad({
    super.key,
    this.length = 6,
    required this.value,
    required this.onChanged,
    this.onCompleted,
    this.hasError = false,
    this.isBusy = false,
    this.leadingAction,
  });

  void _press(String digit) {
    if (isBusy) return;
    if (value.length >= length) return;

    HapticFeedback.selectionClick();
    final next = value + digit;
    onChanged(next);

    if (next.length == length) {
      onCompleted?.call();
    }
  }

  void _backspace() {
    if (isBusy || value.isEmpty) return;
    HapticFeedback.selectionClick();
    onChanged(value.substring(0, value.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PinDots(length: length, filled: value.length, hasError: hasError),
        const SizedBox(height: 36),
        _buildKeypad(),
      ],
    );
  }

  Widget _buildKeypad() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: row.map((d) => _KeyButton(label: d, onTap: () => _press(d))).toList(),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: Center(child: leadingAction ?? const SizedBox.shrink()),
              ),
              _KeyButton(label: '0', onTap: () => _press('0')),
              SizedBox(
                width: 76,
                height: 76,
                child: Center(
                  child: IconButton(
                    onPressed: _backspace,
                    icon: const Icon(Icons.backspace_outlined),
                    color: BudgetMindColors.textMuted,
                    iconSize: 24,
                    tooltip: 'Delete',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeyButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Material(
          color: BudgetMindColors.surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The row of dots, which shakes horizontally when [hasError] flips true.
class _PinDots extends StatefulWidget {
  final int length;
  final int filled;
  final bool hasError;

  const _PinDots({required this.length, required this.filled, required this.hasError});

  @override
  State<_PinDots> createState() => _PinDotsState();
}

class _PinDotsState extends State<_PinDots> with SingleTickerProviderStateMixin {
  late final AnimationController _shake;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant _PinDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasError && !oldWidget.hasError) {
      _shake.forward(from: 0);
      HapticFeedback.heavyImpact();
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        // Three decaying oscillations either side of centre.
        final t = _shake.value;
        final offset = t == 0
            ? 0.0
            : (1 - t) * 12 * math.sin(t * 3 * 2 * math.pi);
        return Transform.translate(offset: Offset(offset, 0), child: child);
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(widget.length, (i) {
          final isFilled = i < widget.filled;
          final color = widget.hasError
              ? BudgetMindColors.danger
              : (isFilled ? BudgetMindColors.primary : Colors.transparent);

          return AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: widget.hasError
                    ? BudgetMindColors.danger
                    : (isFilled ? BudgetMindColors.primary : BudgetMindColors.textMuted),
                width: 1.6,
              ),
            ),
          );
        }),
      ),
    );
  }
}
