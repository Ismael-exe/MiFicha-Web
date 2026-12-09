import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class MiFichaBrandLogo extends StatefulWidget {
  final double size;
  final bool showText;

  const MiFichaBrandLogo({
    super.key,
    this.size = 54,
    this.showText = true,
  });

  @override
  State<MiFichaBrandLogo> createState() => _MiFichaBrandLogoState();
}

class _MiFichaBrandLogoState extends State<MiFichaBrandLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _crossProgress;
  late final Animation<double> _pulseProgress;
  late final Animation<double> _textFade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _crossProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
    );
    _pulseProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.45, 0.95, curve: Curves.easeInOutCubic),
    );
    _textFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 1.0, curve: Curves.easeOut),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _TopBrandLogoPainter(
                  crossProgress: _crossProgress.value,
                  pulseProgress: _pulseProgress.value,
                  navyColor: AppColors.navyPrimary,
                  emeraldColor: AppColors.emeraldMuted,
                  pulseColor: AppColors.bgLight,
                ),
              );
            },
          ),
        ),
        if (widget.showText) ...[
          SizedBox(width: widget.size * 0.26),
          FadeTransition(
            opacity: _textFade,
            child: Text(
              'MiFicha',
              style: TextStyle(
                fontSize: widget.size * 0.63,
                fontWeight: FontWeight.w700,
                color: AppColors.navyPrimary,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TopBrandLogoPainter extends CustomPainter {
  final double crossProgress;
  final double pulseProgress;
  final Color navyColor;
  final Color emeraldColor;
  final Color pulseColor;

  _TopBrandLogoPainter({
    required this.crossProgress,
    required this.pulseProgress,
    required this.navyColor,
    required this.emeraldColor,
    required this.pulseColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (crossProgress <= 0) return;

    canvas.save();
    final revealTop = size.height * (1.0 - crossProgress);
    canvas.clipRect(Rect.fromLTRB(0, revealTop, size.width, size.height));

    final armW = size.width * 0.34;
    final cx = size.width / 2;
    final cy = size.height / 2;

    // Mitad izquierda en azul marino
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, cx - 1, size.height));
    _drawCrossShape(canvas, size, armW, navyColor);
    canvas.restore();

    // Mitad derecha en verde esmeralda sobrio
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(cx + 1, 0, size.width, size.height));
    _drawCrossShape(canvas, size, armW, emeraldColor);
    canvas.restore();

    // Línea de pulso que cruza el emblema
    if (pulseProgress > 0) {
      final scale = size.width / 54.0;
      final pulsePath = Path()
        ..moveTo(0, cy)
        ..lineTo(cx - 10 * scale, cy)
        ..lineTo(cx - 5 * scale, cy - 11 * scale)
        ..lineTo(cx, cy + 13 * scale)
        ..lineTo(cx + 5 * scale, cy - 9 * scale)
        ..lineTo(cx + 10 * scale, cy)
        ..lineTo(size.width, cy);

      final pulsePaint = Paint()
        ..color = pulseColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      for (final metric in pulsePath.computeMetrics()) {
        canvas.drawPath(
          metric.extractPath(0, metric.length * pulseProgress),
          pulsePaint,
        );
      }
    }

    canvas.restore();
  }

  void _drawCrossShape(Canvas canvas, Size size, double armW, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final rectV = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: armW,
        height: size.height,
      ),
      const Radius.circular(3),
    );
    final rectH = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: size.width,
        height: armW,
      ),
      const Radius.circular(3),
    );

    canvas.drawRRect(rectV, paint);
    canvas.drawRRect(rectH, paint);
  }

  @override
  bool shouldRepaint(covariant _TopBrandLogoPainter oldDelegate) {
    return oldDelegate.crossProgress != crossProgress ||
        oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.navyColor != navyColor ||
        oldDelegate.emeraldColor != emeraldColor ||
        oldDelegate.pulseColor != pulseColor;
  }
}