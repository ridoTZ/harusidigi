import 'package:flutter/material.dart';

/// Shared Harusi Digital colors and layout widgets.
abstract final class HarusiColors {
  static const gold = Color(0xFFC9A96E);
  static const dark = Color(0xFF1A1410);
  static const cream = Color(0xFFFAF7F2);
  static const muted = Color(0xFF7A6A60);
  static const border = Color(0xFFE8DDD5);
}

class HarusiBackButton extends StatelessWidget {
  final VoidCallback onTap;

  const HarusiBackButton({required this.onTap, super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
            ),
          ],
        ),
        child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: HarusiColors.dark),
      ),
    );
  }
}

class HarusiPageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;

  const HarusiPageHeader({
    required this.title,
    required this.subtitle,
    this.trailing,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HarusiBackButton(onTap: () => Navigator.pop(context)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: HarusiColors.dark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: HarusiColors.muted, height: 1.35),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class HarusiCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const HarusiCard({
    required this.child,
    this.padding = const EdgeInsets.all(18),
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HarusiColors.border),
      ),
      child: child,
    );
  }
}

class HarusiSectionTitle extends StatelessWidget {
  final String title;
  final String? hint;

  const HarusiSectionTitle({required this.title, this.hint, super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: HarusiColors.dark,
          ),
        ),
        if (hint != null) ...[
          const SizedBox(height: 4),
          Text(hint!, style: const TextStyle(fontSize: 12, color: HarusiColors.muted, height: 1.4)),
        ],
      ],
    );
  }
}

class HarusiPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  const HarusiPrimaryButton({
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: loading ? null : onPressed,
      icon: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Icon(icon ?? Icons.check, size: 18),
      label: Text(loading ? 'Inasubiri...' : label),
      style: ElevatedButton.styleFrom(
        backgroundColor: HarusiColors.dark,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

void harusiSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: HarusiColors.dark),
  );
}
