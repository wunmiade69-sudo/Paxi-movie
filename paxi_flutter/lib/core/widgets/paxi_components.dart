import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/paxi_theme.dart';

class PaxiBrandLockup extends StatelessWidget {
  const PaxiBrandLockup({this.iconSize = 34, super.key});

  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'PAXI Movie',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconSize,
            height: iconSize,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: PaxiColors.card,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: PaxiColors.gold.withValues(alpha: 0.22),
              ),
            ),
            child: SvgPicture.asset(
              'assets/brand/paxi_icon.svg',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 9),
          const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PAXI',
                style: TextStyle(
                  color: PaxiColors.goldOnDark,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.9,
                  height: 1.0,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'MOVIE',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.6,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PaxiSectionHeader extends StatelessWidget {
  const PaxiSectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class PaxiEmptyState extends StatelessWidget {
  const PaxiEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: PaxiColors.gold.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: PaxiColors.gold.withValues(alpha: 0.2),
                  ),
                ),
                child: Icon(icon, size: 36, color: PaxiColors.goldOnDark),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: PaxiColors.textSecondary,
                  height: 1.5,
                ),
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: 20),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class PaxiStatusChip extends StatelessWidget {
  const PaxiStatusChip({required this.label, this.icon, super.key});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: PaxiColors.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: PaxiColors.gold.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: PaxiColors.goldOnDark),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              color: PaxiColors.goldOnDark,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class PaxiSurface extends StatelessWidget {
  const PaxiSurface({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: PaxiColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PaxiColors.border),
      ),
      child: child,
    );
  }
}
