import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../core/format.dart';

/// Screen with the purple aura header, like every screen in the prototype.
class AuraPage extends StatelessWidget {
  const AuraPage({
    super.key,
    this.title,
    this.subtitle,
    this.back = false,
    this.leading,
    this.actions = const [],
    required this.children,
    this.auraHeight = 320,
    this.bottomPadding = 24,
    this.onRefresh,
  });

  final String? title;
  final String? subtitle;
  final bool back;
  final Widget? leading;
  final List<Widget> actions;
  final List<Widget> children;
  final double auraHeight;
  final double bottomPadding;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: EdgeInsets.fromLTRB(16, 18, 16, bottomPadding),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 12), child: c)],
    );
    return Scaffold(
      backgroundColor: Brand.bg,
      body: Stack(
        children: [
          Positioned(top: 0, left: 0, right: 0, height: auraHeight, child: const AuraBackground()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                if (title != null || leading != null || back)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                    child: Row(
                      children: [
                        if (back) ...[
                          GlassButton(icon: Icons.arrow_forward_rounded, tooltip: 'رجوع', onTap: () => Navigator.of(context).maybePop()),
                          const SizedBox(width: 12),
                        ],
                        if (leading != null) ...[leading!, const SizedBox(width: 12)],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (subtitle != null && leading != null)
                                Text(subtitle!, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12.5)),
                              if (title != null)
                                Text(title!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: Colors.white, fontSize: leading != null ? 18 : 21, fontWeight: FontWeight.w700, height: 1.3)),
                              if (subtitle != null && leading == null)
                                Text(subtitle!, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12.5)),
                            ],
                          ),
                        ),
                        ...actions,
                      ],
                    ),
                  ),
                Expanded(child: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuraBackground extends StatelessWidget {
  const AuraBackground({super.key});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Container(decoration: const BoxDecoration(gradient: Brand.aura)),
      Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(-0.8, -1.1), radius: 0.9, colors: [Color(0x6BE879B0), Color(0x00E879B0)]),
        ),
      ),
    ]);
  }
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x0F421C63)),
        boxShadow: Brand.shadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

enum TagKind { ok, wait, no, purple, grey }

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.kind = TagKind.purple, this.icon});
  final String text;
  final TagKind kind;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      TagKind.ok => (Brand.okBg, Brand.ok),
      TagKind.wait => (Brand.waitBg, Brand.wait),
      TagKind.no => (Brand.noBg, Brand.no),
      TagKind.purple => (Brand.tint, Brand.tintInk),
      TagKind.grey => (const Color(0xFFF1EEF4), Brand.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Flexible(child: Text(text, style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

Widget statusTag(String? status) => switch (status) {
      'approved' => const Tag('معتمد', kind: TagKind.ok, icon: Icons.check_rounded),
      'rejected' => const Tag('مرفوض', kind: TagKind.no),
      'cancelled' => const Tag('ملغي', kind: TagKind.grey),
      'draft' => const Tag('مسودة', kind: TagKind.grey),
      _ => const Tag('قيد الاعتماد', kind: TagKind.wait, icon: Icons.schedule_rounded),
    };

class IconTile extends StatelessWidget {
  const IconTile({super.key, this.icon, this.text, this.size = 42, this.gradient = false});
  final IconData? icon;
  final String? text;
  final double size;
  final bool gradient;
  @override
  Widget build(BuildContext context) {
    final fg = gradient ? Colors.white : Brand.tintInk;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: gradient ? null : Brand.tint,
        gradient: gradient ? Brand.grad : null,
        borderRadius: BorderRadius.circular(size * .31),
      ),
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, color: fg, size: size * .48)
          : Text(text ?? '', style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
    );
  }
}

class GradButton extends StatelessWidget {
  const GradButton({super.key, required this.label, this.icon, this.onPressed, this.busy = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Opacity(
      opacity: enabled || busy ? 1 : .45,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          gradient: Brand.grad,
          borderRadius: BorderRadius.circular(16),
          boxShadow: enabled ? const [BoxShadow(color: Color(0xB36A3A88), blurRadius: 24, offset: Offset(0, 12), spreadRadius: -12)] : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
                      Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

class OutlineBtn extends StatelessWidget {
  const OutlineBtn({super.key, required this.label, this.icon, this.onPressed, this.danger = false, this.busy = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool danger;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final fg = danger ? Brand.no : Brand.deep;
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          backgroundColor: Colors.white,
          side: BorderSide(color: danger ? const Color(0x40B3261E) : Brand.field, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        child: busy
            ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Text(label),
              ]),
      ),
    );
  }
}

class GlassButton extends StatelessWidget {
  const GlassButton({super.key, this.icon, this.label, required this.onTap, this.tooltip, this.badge});
  final IconData? icon;
  final String? label;
  final VoidCallback onTap;
  final String? tooltip;
  final int? badge;
  @override
  Widget build(BuildContext context) {
    final body = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: const Color(0x24FFFFFF),
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 44,
              constraints: const BoxConstraints(minWidth: 44),
              padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 12),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0x38FFFFFF)),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (label != null) Text(label!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                if (label != null && icon != null) const SizedBox(width: 6),
                if (icon != null) Icon(icon, color: Colors.white, size: 22),
              ]),
            ),
          ),
        ),
      ),
    );
    return Tooltip(
      message: tooltip ?? label ?? '',
      child: Stack(clipBehavior: Clip.none, children: [
        body,
        if (badge != null && badge! > 0)
          Positioned(
            top: 4,
            left: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
              decoration: BoxDecoration(color: const Color(0xFFF48CC0), borderRadius: BorderRadius.circular(9)),
              alignment: Alignment.center,
              child: Text('$badge', style: const TextStyle(color: Brand.p9, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ),
          ),
      ]),
    );
  }
}

/// Horizontal filter chips. [onAura] = glass style for chips sitting on the purple header.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({super.key, required this.options, required this.value, required this.onChanged, this.onAura = false});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool onAura;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final (v, label) = options[i];
          final on = v == value;
          final bg = onAura ? (on ? Colors.white : const Color(0x24FFFFFF)) : (on ? Brand.deep : Colors.white);
          final fg = onAura ? (on ? Brand.deep : Colors.white) : (on ? Colors.white : const Color(0xFF3B3542));
          final border = onAura ? const Color(0x47FFFFFF) : (on ? Brand.deep : const Color(0x24421C63));
          return Material(
            color: bg,
            shape: StadiumBorder(side: BorderSide(color: border)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onChanged(v),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(child: Text(label, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600))),
              ),
            ),
          );
        },
      ),
    );
  }
}

class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFE9E1F1), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (final (v, label) in options)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: v == value ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: v == value ? const [BoxShadow(color: Color(0x1F3A1758), blurRadius: 8, offset: Offset(0, 2))] : null,
                ),
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: v == value ? FontWeight.w700 : FontWeight.w500, color: v == value ? Brand.deep : Brand.muted)),
              ),
            ),
          ),
      ]),
    );
  }
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 12.5, this.align});
  final String text;
  final double size;
  final TextAlign? align;
  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, style: TextStyle(color: Brand.muted, fontSize: size));
}

class Num extends StatelessWidget {
  const Num(this.text, {super.key, this.size = 17, this.color = Brand.ink});
  final String text;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color, letterSpacing: -.3, fontFeatures: const [FontFeature.tabularFigures()]));
}

class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.leading, required this.title, this.subtitle, this.trailing, this.onTap});
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              if (subtitle != null) Muted(subtitle!),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      ),
    );
  }
}

/// A card of rows separated by hairlines.
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children, this.empty = 'لا يوجد شيء هنا'});
  final List<Widget> children;
  final String empty;
  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: children.isEmpty
          ? Padding(padding: const EdgeInsets.symmetric(vertical: 28), child: Center(child: Muted(empty, size: 13.5)))
          : Column(children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Brand.line),
                children[i],
              ]
            ]),
    );
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar(this.value, {super.key, this.height = 8});
  final double value;
  final double height;
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: Container(
        height: height,
        color: const Color(0xFFF0EBF4),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0, 1).toDouble(),
          child: Container(decoration: const BoxDecoration(gradient: Brand.grad)),
        ),
      ),
    );
  }
}

class LoadingCard extends StatelessWidget {
  const LoadingCard({super.key});
  @override
  Widget build(BuildContext context) => const AppCard(
        child: SizedBox(height: 80, child: Center(child: CircularProgressIndicator(color: Brand.purple))),
      );
}

class ErrorCard extends StatelessWidget {
  const ErrorCard(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(children: [
          const Icon(Icons.cloud_off_rounded, color: Brand.muted, size: 30),
          const SizedBox(height: 8),
          Text('$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5)),
          if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
        ]),
      );
}

Future<T?> showAppSheet<T>(BuildContext context, {required List<Widget> children}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: const Color(0x73140A1E),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: Brand.field, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
          ]),
        ),
      ),
    ),
  );
}

void toast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: error ? Brand.no : Brand.p9,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ));
}

/// Labelled text field in the prototype's style.
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    required this.label,
    this.controller,
    this.icon,
    this.hint,
    this.error,
    this.helper,
    this.keyboardType,
    this.obscure = false,
    this.maxLines = 1,
    this.ltr = false,
    this.suffix,
    this.onChanged,
    this.maxLength,
    this.inputFormatters,
    this.labelTrailing,
    this.dark = false,
  });
  final String label;
  final TextEditingController? controller;
  final IconData? icon;
  final String? hint;
  final String? error;
  final Widget? helper;
  final TextInputType? keyboardType;
  final bool obscure;
  final int maxLines;
  final bool ltr;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? labelTrailing;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final border = error != null ? Brand.no : Brand.field;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: dark ? Colors.white : const Color(0xFF3B3542))),
        ),
        if (labelTrailing != null) labelTrailing!,
      ]),
      const SizedBox(height: 6),
      TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        maxLines: maxLines,
        maxLength: maxLength,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        textDirection: ltr ? TextDirection.ltr : null,
        style: const TextStyle(fontSize: 16, color: Brand.ink),
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFFA49CB0)),
          prefixIcon: icon == null ? null : Icon(icon, color: const Color(0xFF837B8E), size: 20),
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: border, width: 1.5)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide(color: error != null ? Brand.no : Brand.purple, width: 1.5),
          ),
        ),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(error!, style: TextStyle(color: dark ? const Color(0xFFFFB4AB) : Brand.no, fontSize: 12.5, fontWeight: FontWeight.w600)),
        )
      else if (helper != null)
        Padding(padding: const EdgeInsets.only(top: 6), child: helper!),
    ]);
  }
}


/// Employee photo from the server (`avatar` / `image_128` as base64), or the initials when there is none.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.me, required this.name, required this.size, required this.radius, this.fontSize = 16, this.background});
  final Map? me;
  final String name;
  final double size;
  final double radius;
  final double fontSize;
  final Color? background;

  static Uint8List? bytesOf(Map? me) {
    final raw = me?['avatar'] ?? me?['image_128'] ?? me?['photo'];
    if (raw is! String || raw.isEmpty) return null;
    try {
      return base64Decode(raw.contains(',') ? raw.split(',').last : raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = bytesOf(me);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: background,
        alignment: Alignment.center,
        child: bytes != null
            ? Image.memory(bytes, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true,
                errorBuilder: (_, __, ___) => _initials())
            : _initials(),
      ),
    );
  }

  Widget _initials() => Text(initials(name), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: fontSize));
}
