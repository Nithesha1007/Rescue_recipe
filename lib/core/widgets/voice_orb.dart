import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum VoiceOrbState { idle, listening, processing }

/// Animated gradient orb with ripple waves that react to mic sound [level] (0..1)
/// and distinct visual states for [VoiceOrbState.idle], [VoiceOrbState.listening],
/// and [VoiceOrbState.processing].
class VoiceOrb extends StatefulWidget {
  const VoiceOrb({
    super.key,
    this.level = 0,
    this.active = false,
    this.state,
    this.size = AppSizes.orb,
    this.semanticLabel = 'Voice orb',
  });

  final double level;
  final bool active;
  final VoiceOrbState? state;
  final double size;
  final String semanticLabel;

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  VoiceOrbState get _effectiveState =>
      widget.state ??
      (widget.active ? VoiceOrbState.listening : VoiceOrbState.idle);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final orbState = _effectiveState;
    final double target = orbState == VoiceOrbState.listening
        ? widget.level.clamp(0.0, 1.0).toDouble()
        : (orbState == VoiceOrbState.processing ? 0.5 : 0.0);

    return Semantics(
      label: widget.semanticLabel,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double available = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : widget.size;
            final double dimension = math.min(widget.size, available);
            return SizedBox.square(
              dimension: dimension,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: target),
                duration: AppDurations.fast,
                builder: (context, level, _) => AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => RepaintBoundary(
                    child: CustomPaint(
                      painter: _OrbPainter(
                        orbState: orbState,
                        level: level,
                        phase: _controller.value * 2 * math.pi,
                        highlight: tokens.orbHighlight,
                        core: tokens.orbCore,
                        shade: tokens.orbShade,
                        accent: tokens.orbAccent,
                        glow: tokens.orbGlow,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  const _OrbPainter({
    required this.orbState,
    required this.level,
    required this.phase,
    required this.highlight,
    required this.core,
    required this.shade,
    required this.accent,
    required this.glow,
  });

  final VoiceOrbState orbState;
  final double level;
  final double phase;
  final Color highlight;
  final Color core;
  final Color shade;
  final Color accent;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double unit = size.shortestSide;
    final double breath = 1 + 0.03 * math.sin(phase);
    final double coreRadius = unit *
        0.22 *
        breath *
        (orbState == VoiceOrbState.listening ? (1 + 0.14 * level) : 1.0);

    // Outer radial glow
    final Rect glowRect = Rect.fromCircle(center: center, radius: unit / 2);
    canvas.drawCircle(
      center,
      unit / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (orbState == VoiceOrbState.processing ? AppColors.lime : glow)
                .withValues(alpha: 0.28 + 0.35 * level),
            glow.withValues(alpha: 0),
          ],
        ).createShader(glowRect),
    );

    // Concentric ripple waves when listening (reacting to sound level)
    if (orbState == VoiceOrbState.listening) {
      for (int r = 0; r < 3; r++) {
        final double progress = ((phase / (2 * math.pi)) + r / 3) % 1.0;
        final double rippleRadius = coreRadius * (1.15 + progress * (1.05 + 0.45 * level));
        final double alpha = ((1.0 - progress) * (0.35 + 0.45 * level)).clamp(0.0, 0.8);
        canvas.drawCircle(
          center,
          rippleRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = unit * (0.012 + 0.01 * level)
            ..color = (r.isEven ? core : accent).withValues(alpha: alpha),
        );
      }
    }

    // Waveform rings (calm in idle, dynamic in listening, swirling in processing)
    final int ringCount = orbState == VoiceOrbState.idle ? 2 : 3;
    for (int k = 0; k < ringCount; k++) {
      final int lobes = 4 + k * 2;
      final double direction = k.isEven ? 1.0 : -1.0;
      final double base = coreRadius * (1.26 + 0.18 * k);
      final double amplitude = orbState == VoiceOrbState.idle
          ? unit * 0.005
          : unit * (0.008 + 0.006 * k) + unit * 0.045 * level * (1 - 0.25 * k);

      final Path path = Path();
      const int steps = 100;
      for (int i = 0; i <= steps; i++) {
        final double angle = 2 * math.pi * i / steps;
        final double radius =
            base + amplitude * math.sin(angle * lobes + direction * phase * (k + 1));
        final Offset point =
            center + Offset(math.cos(angle), math.sin(angle)) * radius;
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();

      final Color ringColor = orbState == VoiceOrbState.processing
          ? (k.isEven ? AppColors.lime : AppColors.forestMid)
          : (k == 2 ? accent : core);

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * 0.01
          ..color = ringColor.withValues(alpha: 0.7 - 0.15 * k),
      );
    }

    // Processing rotating arc sweep
    if (orbState == VoiceOrbState.processing) {
      final Rect arcRect = Rect.fromCircle(center: center, radius: coreRadius * 1.18);
      canvas.drawArc(
        arcRect,
        phase,
        math.pi * 0.85,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * 0.02
          ..strokeCap = StrokeCap.round
          ..color = AppColors.orange,
      );
    }

    // Core gradient sphere
    final Rect coreRect = Rect.fromCircle(center: center, radius: coreRadius);
    final List<Color> sphereColors = switch (orbState) {
      VoiceOrbState.idle => [highlight, core.withValues(alpha: 0.85), shade],
      VoiceOrbState.listening => [highlight, core, AppColors.orangeDark],
      VoiceOrbState.processing => [AppColors.limeSoft, AppColors.lime, AppColors.forest],
    };

    canvas.drawCircle(
      center,
      coreRadius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: sphereColors,
          stops: const [0, 0.55, 1],
        ).createShader(coreRect),
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) =>
      old.orbState != orbState ||
      old.level != level ||
      old.phase != phase ||
      old.highlight != highlight ||
      old.core != core ||
      old.shade != shade ||
      old.accent != accent ||
      old.glow != glow;
}
