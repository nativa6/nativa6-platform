// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'admin_frame.dart';

bool hasRenderableCosmeticFrame({String? assetUrl, String? animationKey}) =>
    (assetUrl?.trim().isNotEmpty ?? false) || animationKey == 'admin_3d_frame_loop';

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
            child: animationKey == 'admin_3d_frame_loop'
                ? _AdminFrameAssetMotion(
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  )
                : Image.network(
                    url,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
          ),
        ],
      ),
    );
  }
}


class _AdminFrameAssetMotion extends StatefulWidget {
  const _AdminFrameAssetMotion({required this.child});

  final Widget child;

  @override
  State<_AdminFrameAssetMotion> createState() => _AdminFrameAssetMotionState();
}

class _AdminFrameAssetMotionState extends State<_AdminFrameAssetMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final phase = _controller.value * math.pi * 2;
      final pulse = 1 + (math.sin(phase) * .006);
      final shimmer = _controller.value * 3 - 1.5;
      return Transform.rotate(
        angle: math.sin(phase) * .004,
        child: Transform.scale(
          scale: pulse,
          child: ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment(shimmer - .8, -1),
              end: Alignment(shimmer + .8, 1),
              colors: [
                Colors.transparent,
                Colors.white.withOpacity(.34),
                Colors.transparent,
              ],
              stops: const [0, .5, 1],
            ).createShader(bounds),
            child: child,
          ),
        ),
      );
    },
  );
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
                gaplessPlayback: true,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Nativa6RoomEntryAnnouncement extends StatefulWidget {
  const Nativa6RoomEntryAnnouncement({
    super.key,
    required this.assetUrl,
    required this.displayName,
  });

  final String assetUrl;
  final String displayName;

  @override
  State<Nativa6RoomEntryAnnouncement> createState() =>
      _Nativa6RoomEntryAnnouncementState();
}

class _Nativa6RoomEntryAnnouncementState
    extends State<Nativa6RoomEntryAnnouncement>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    child: ScaleTransition(
      scale: CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 310,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
          decoration: BoxDecoration(
            color: const Color(0xF20B0614),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFB34CFF), width: 1.5),
            boxShadow: [
              BoxShadow(color: const Color(0xFF8A18FF).withOpacity(.45), blurRadius: 28),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('CHEGOU NA SALA', style: TextStyle(
                color: Color(0xFFE6C7FF), fontWeight: FontWeight.w900,
                letterSpacing: 2, fontSize: 11,
              )),
              const SizedBox(height: 4),
              SizedBox(
                height: 190,
                width: double.infinity,
                child: Image.network(
                  widget.assetUrl,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.high,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.auto_awesome, size: 74, color: Color(0xFFB34CFF),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFB20BFA), Color(0xFF5B0BB2)],
                  ),
                ),
                child: Text(
                  widget.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
