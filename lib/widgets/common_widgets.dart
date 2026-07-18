import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';

// ── AvatarWidget ──────────────────────────────────────────────────
class AvatarWidget extends StatelessWidget {
  final String initials;
  final Color color;
  final double size;
  final String? imageUrl;
  final bool dot;
  const AvatarWidget({super.key, required this.initials, required this.color,
      this.size = 44, this.imageUrl, this.dot = false});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
    _av(),
    if (dot) Positioned(bottom: 1, right: 1, child: Container(
      width: 10, height: 10,
      decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2)),
    )),
  ]);

  Widget _av() {
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return CircleAvatar(radius: size / 2, backgroundColor: color,
        child: ClipOval(child: CachedNetworkImage(
          imageUrl: imageUrl!, width: size, height: size, fit: BoxFit.cover,
          placeholder: (_, __) => _text(),
          errorWidget: (_, __, ___) => _text(),
        )));
    }
    return _text();
  }

  Widget _text() => CircleAvatar(radius: size / 2, backgroundColor: color,
    child: Text(initials,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.33)));
}

// ── AppButton ─────────────────────────────────────────────────────
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading, outline;
  final IconData? icon;
  const AppButton({super.key, required this.label, this.onPressed,
      this.loading = false, this.outline = false, this.icon});

  @override
  Widget build(BuildContext context) {
    if (outline) return SizedBox(width: double.infinity, height: 50,
      child: OutlinedButton(
        onPressed: loading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _child(AppColors.primary),
      ));
    return SizedBox(width: double.infinity, height: 50,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryLight]),
          borderRadius: BorderRadius.circular(14),
        ),
        child: ElevatedButton(
          onPressed: loading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent, shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: loading
              ? const SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : _child(Colors.white),
        ),
      ));
  }

  Widget _child(Color c) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
    if (icon != null) ...[Icon(icon, size: 18, color: c), const SizedBox(width: 6)],
    Text(label, style: T.t2.copyWith(color: c)),
  ]);
}

// ── AppTextField ─────────────────────────────────────────────────
class AppTextField extends StatelessWidget {
  final String label, hint;
  final TextEditingController controller;
  final bool obscureText;
  final String? helperText, errorText;
  final TextInputType keyboardType;
  final int? maxLength;
  final Widget? suffix;
  final int maxLines;
  const AppTextField({super.key, required this.label, required this.hint,
      required this.controller, this.obscureText = false, this.helperText,
      this.errorText, this.keyboardType = TextInputType.text,
      this.maxLength, this.suffix, this.maxLines = 1});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label.toUpperCase(), style: T.label),
      const SizedBox(height: 6),
      TextFormField(
        controller: controller, obscureText: obscureText,
        keyboardType: keyboardType, maxLength: maxLength, maxLines: maxLines,
        style: T.b1.copyWith(color: AppColors.textDark),
        decoration: InputDecoration(
          hintText: hint, counterText: '', errorText: errorText,
          helperText: helperText,
          helperStyle: T.caption.copyWith(color: AppColors.success),
          suffixIcon: suffix,
        ),
      ),
    ],
  );
}

// ── Misc shared widgets ───────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader({super.key, required this.title});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(title.toUpperCase(), style: T.label),
  );
}

class SkillChip extends StatelessWidget {
  final String label;
  const SkillChip({super.key, required this.label});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4))),
    child: Text(label, style: T.label.copyWith(color: const Color(0xFF1D4ED8), letterSpacing: 0)),
  );
}

class BatchPill extends StatelessWidget {
  final String batch;
  const BatchPill({super.key, required this.batch});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: AppColors.goldLight, borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.goldBorder)),
    child: Text(batch, style: T.label.copyWith(color: AppColors.goldDark, letterSpacing: 0)),
  );
}

class InfoTile extends StatelessWidget {
  final String label, value;
  const InfoTile({super.key, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 1))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label.toUpperCase(), style: T.label),
      const SizedBox(height: 3),
      Text(value, style: T.t2),
    ]),
  );
}

class ErrorBanner extends StatelessWidget {
  final String message;
  const ErrorBanner({super.key, required this.message});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3))),
    child: Row(children: [
      const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(message, style: T.small.copyWith(color: AppColors.error))),
    ]),
  );
}

Widget buildCard({required Widget child, EdgeInsets padding = const EdgeInsets.all(14)}) =>
    Container(
      padding: padding,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.05), blurRadius: 5, offset: const Offset(0, 2))]),
      child: child,
    );

// ── AppSearchBar ──────────────────────────────────────────────────
class AppSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  const AppSearchBar({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.surface,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: T.b2.copyWith(color: AppColors.textDark),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: T.b2.copyWith(color: AppColors.textMuted),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted, size: 20),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, val, __) => val.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    ),
  );
}

