// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'admin_frame.dart';

class Nativa6CosmeticFrame extends StatelessWidget {
  const Nativa6CosmeticFrame({
    super.key,
    required this.child,
    required this.size,
    this.assetUrl,
    this.animationKey,
    this.avatarInset = .205,
  });

  final Widget child;
  final double size;
  final String? assetUrl;
  final String? animationKey;
  final double avatarInset;

  @override
  Widget build(BuildContext context) {
    final url = assetUrl?.trim() ?? '';
    if (url.isEmpty) {
      if (animationKey == 'admin_3d_frame_loop') {
        return Nativa6AdminFrame(size: size, child: child);
      }
      return child;
    }

    final inset = avatarInset.clamp(.12, .35).toDouble();
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: size * inset,
            right: size * inset,
            top: size * inset,
            bottom: size * inset,
            child: ClipOval(child: child),
          ),
          Positioned.fill(
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

class Nativa6EntryEffect extends StatefulWidget {
  const Nativa6EntryEffect({
    super.key,
    required this.child,
    required this.assetUrl,
    required this.size,
  });

  final Widget child;
  final String assetUrl;
  final double size;

  @override
  State<Nativa6EntryEffect> createState() => _Nativa6EntryEffectState();
}

class _Nativa6EntryEffectState extends State<Nativa6EntryEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opacity = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(.72, 1, curve: Curves.easeOut),
      ),
    );
    final scale = Tween<double>(begin: .72, end: 1.18).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeOutBack),
    );
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          widget.child,
          FadeTransition(
            opacity: opacity,
            child: ScaleTransition(
              scale: scale,
              child: Image.network(
                widget.assetUrl,
                width: widget.size,
                height: widget.size,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
