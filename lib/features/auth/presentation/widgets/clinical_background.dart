import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class ClinicalBackground extends StatefulWidget {
  final Widget child;

  const ClinicalBackground({super.key, required this.child});

  @override
  State<ClinicalBackground> createState() => _ClinicalBackgroundState();
}

class _ClinicalBackgroundState extends State<ClinicalBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ambientController;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _ambientController,
            builder: (context, _) {
              return CustomPaint(
                painter: _WebClinicalBackgroundPainter(
                  ambientValue: _ambientController.value,
                ),
              );
            },
          ),
        ),
        Positioned.fill(child: widget.child),
      ],
    );
  }
}

enum _MedicalIconKind { stethoscope, pill, prescription, syringe }

class _ScatteredMedicalItem {
  final _MedicalIconKind kind;
  final double relX;
  final double relY;
  final double scale;
  final double angle;
  final double alphaMultiplier;
  final double driftFactor;

  const _ScatteredMedicalItem({
    required this.kind,
    required this.relX,
    required this.relY,
    required this.scale,
    required this.angle,
    this.alphaMultiplier = 1.0,
    this.driftFactor = 1.0,
  });
}

class _WebClinicalBackgroundPainter extends CustomPainter {
  final double ambientValue;

  _WebClinicalBackgroundPainter({required this.ambientValue});

  // Elementos repartidos por toda la pantalla (evitando el centro ocupado por la tarjeta)
  static const List<_ScatteredMedicalItem> _items = [
    // Esquina superior izquierda y franja izquierda
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.stethoscope,
      relX: 0.08,
      relY: 0.14,
      scale: 0.95,
      angle: -0.18,
      alphaMultiplier: 1.05,
      driftFactor: 0.8,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.pill,
      relX: 0.19,
      relY: 0.28,
      scale: 0.78,
      angle: 0.42,
      alphaMultiplier: 0.85,
      driftFactor: -0.9,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.prescription,
      relX: 0.06,
      relY: 0.44,
      scale: 0.82,
      angle: -0.10,
      alphaMultiplier: 0.80,
      driftFactor: 1.0,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.syringe,
      relX: 0.21,
      relY: 0.62,
      scale: 0.80,
      angle: -0.45,
      alphaMultiplier: 0.82,
      driftFactor: -0.7,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.pill,
      relX: 0.09,
      relY: 0.84,
      scale: 0.92,
      angle: -0.35,
      alphaMultiplier: 1.0,
      driftFactor: 0.9,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.stethoscope,
      relX: 0.25,
      relY: 0.90,
      scale: 0.72,
      angle: 0.25,
      alphaMultiplier: 0.75,
      driftFactor: -0.6,
    ),

    // Arriba y abajo al centro-lateral (zonas libres fuera del formulario)
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.pill,
      relX: 0.36,
      relY: 0.08,
      scale: 0.72,
      angle: 0.20,
      alphaMultiplier: 0.78,
      driftFactor: 0.7,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.syringe,
      relX: 0.64,
      relY: 0.09,
      scale: 0.74,
      angle: -0.60,
      alphaMultiplier: 0.78,
      driftFactor: -0.8,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.prescription,
      relX: 0.40,
      relY: 0.92,
      scale: 0.74,
      angle: 0.08,
      alphaMultiplier: 0.75,
      driftFactor: 0.6,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.pill,
      relX: 0.60,
      relY: 0.91,
      scale: 0.80,
      angle: -0.28,
      alphaMultiplier: 0.82,
      driftFactor: -0.7,
    ),

    // Esquina superior derecha y franja derecha
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.prescription,
      relX: 0.91,
      relY: 0.15,
      scale: 0.96,
      angle: 0.12,
      alphaMultiplier: 1.05,
      driftFactor: -0.9,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.syringe,
      relX: 0.80,
      relY: 0.30,
      scale: 0.78,
      angle: -0.40,
      alphaMultiplier: 0.85,
      driftFactor: 0.8,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.pill,
      relX: 0.93,
      relY: 0.47,
      scale: 0.84,
      angle: 0.52,
      alphaMultiplier: 0.82,
      driftFactor: -1.0,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.stethoscope,
      relX: 0.79,
      relY: 0.64,
      scale: 0.80,
      angle: -0.15,
      alphaMultiplier: 0.82,
      driftFactor: 0.7,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.syringe,
      relX: 0.90,
      relY: 0.82,
      scale: 0.94,
      angle: -0.55,
      alphaMultiplier: 1.0,
      driftFactor: -0.8,
    ),
    _ScatteredMedicalItem(
      kind: _MedicalIconKind.prescription,
      relX: 0.75,
      relY: 0.89,
      scale: 0.72,
      angle: -0.08,
      alphaMultiplier: 0.75,
      driftFactor: 0.9,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Degradado clínico base
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFF7F9F8),
          Color(0xFFECF2EF),
          Color(0xFFE1ECE7),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // 2. Resplandores ambientales suaves
    final drift = (ambientValue - 0.5) * 14.0;

    final leftGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.emeraldMuted.withValues(alpha: 0.10),
          AppColors.emeraldMuted.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.16 + drift, size.height * 0.24 - drift),
          radius: math.max(size.width, size.height) * 0.34,
        ),
      );
    canvas.drawRect(rect, leftGlow);

    final rightGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.navyPrimary.withValues(alpha: 0.08),
          AppColors.navyPrimary.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.84 - drift, size.height * 0.76 + drift),
          radius: math.max(size.width, size.height) * 0.36,
        ),
      );
    canvas.drawRect(rect, rightGlow);

    // 3. Cuadrícula clínica adaptable a toda la pantalla
    const gridStep = 32.0;
    final gridPaint = Paint()
      ..color = AppColors.navyPrimary.withValues(alpha: 0.03)
      ..strokeWidth = 1.0;

    for (double x = 0; x <= size.width; x += gridStep) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += gridStep) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 4. Dibujos médicos repartidos por toda la pantalla
    final baseFloat = (ambientValue - 0.5) * 6.0;
    for (final item in _items) {
      // En pantallas angostas mostramos solo los de los extremos exteriores
      if (size.width < 720 && item.relX > 0.22 && item.relX < 0.78) {
        continue;
      }

      final pos = Offset(
        size.width * item.relX,
        size.height * item.relY + baseFloat * item.driftFactor,
      );

      final navy = AppColors.navyPrimary.withValues(
        alpha: (0.13 * item.alphaMultiplier).clamp(0.04, 0.22),
      );
      final emerald = AppColors.emeraldMuted.withValues(
        alpha: (0.17 * item.alphaMultiplier).clamp(0.05, 0.26),
      );

      switch (item.kind) {
        case _MedicalIconKind.stethoscope:
          _drawStethoscope(
            canvas,
            pos,
            scale: item.scale,
            angle: item.angle,
            strokeColor: navy,
            accentColor: emerald,
          );
        case _MedicalIconKind.pill:
          _drawPillTablet(
            canvas,
            pos,
            scale: item.scale,
            angle: item.angle,
            strokeColor: emerald,
          );
        case _MedicalIconKind.prescription:
          _drawPrescription(
            canvas,
            pos,
            scale: item.scale,
            angle: item.angle,
            strokeColor: navy,
            accentColor: emerald,
          );
        case _MedicalIconKind.syringe:
          _drawSyringe(
            canvas,
            pos,
            scale: item.scale,
            angle: item.angle,
            strokeColor: navy,
            accentColor: emerald,
          );
      }
    }

    // 5. Líneas de electrocardiograma con múltiples latidos repartidas
    final ecgPaint = Paint()
      ..color = AppColors.emeraldMuted.withValues(alpha: 0.17)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final subtleEcgPaint = Paint()
      ..color = AppColors.navyPrimary.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final waveShift = (ambientValue - 0.5) * 3.0;

    // Izquierda media (3 ciclos)
    final leftStartX = math.max(12.0, size.width * 0.03);
    final leftEndX = math.min(size.width * 0.29, size.width - 12.0);
    if (leftEndX - leftStartX > 110) {
      _drawMultiBeatEcg(
        canvas,
        startX: leftStartX,
        endX: leftEndX,
        baselineY: size.height * 0.54 + waveShift,
        beats: 3,
        amplitudeScale: 1.0,
        paint: ecgPaint,
      );
    }

    // Izquierda inferior (2 ciclos)
    if (leftEndX - leftStartX > 110) {
      _drawMultiBeatEcg(
        canvas,
        startX: leftStartX + 12,
        endX: leftEndX - 10,
        baselineY: size.height * 0.74 - waveShift,
        beats: 2,
        amplitudeScale: 0.8,
        paint: subtleEcgPaint,
      );
    }

    // Derecha media (3 ciclos)
    final rightStartX = math.max(size.width * 0.71, 12.0);
    final rightEndX = math.max(rightStartX, size.width * 0.97);
    if (rightEndX - rightStartX > 110) {
      _drawMultiBeatEcg(
        canvas,
        startX: rightStartX,
        endX: rightEndX,
        baselineY: size.height * 0.42 - waveShift,
        beats: 3,
        amplitudeScale: 1.0,
        paint: ecgPaint,
      );
    }

    // Derecha inferior (2 ciclos)
    if (rightEndX - rightStartX > 110) {
      _drawMultiBeatEcg(
        canvas,
        startX: rightStartX + 10,
        endX: rightEndX - 12,
        baselineY: size.height * 0.72 + waveShift,
        beats: 2,
        amplitudeScale: 0.8,
        paint: subtleEcgPaint,
      );
    }
  }

  void _drawMultiBeatEcg(
    Canvas canvas, {
    required double startX,
    required double endX,
    required double baselineY,
    required int beats,
    required double amplitudeScale,
    required Paint paint,
  }) {
    final totalWidth = endX - startX;
    final beatWidth = totalWidth / beats;
    final path = Path()..moveTo(startX, baselineY);

    for (int i = 0; i < beats; i++) {
      final bStart = startX + i * beatWidth;

      path.lineTo(bStart + beatWidth * 0.14, baselineY);
      path.quadraticBezierTo(
        bStart + beatWidth * 0.20,
        baselineY - 5.0 * amplitudeScale,
        bStart + beatWidth * 0.26,
        baselineY,
      );
      path.lineTo(bStart + beatWidth * 0.34, baselineY);
      path.lineTo(bStart + beatWidth * 0.38, baselineY + 4.5 * amplitudeScale);
      path.lineTo(bStart + beatWidth * 0.44, baselineY - 17.0 * amplitudeScale);
      path.lineTo(bStart + beatWidth * 0.50, baselineY + 11.0 * amplitudeScale);
      path.lineTo(bStart + beatWidth * 0.55, baselineY);
      path.quadraticBezierTo(
        bStart + beatWidth * 0.68,
        baselineY - 7.5 * amplitudeScale,
        bStart + beatWidth * 0.80,
        baselineY,
      );
      path.lineTo(bStart + beatWidth, baselineY);
    }

    canvas.drawPath(path, paint);
  }

  void _drawStethoscope(
    Canvas canvas,
    Offset center, {
    required double scale,
    required double angle,
    required Color strokeColor,
    required Color accentColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);

    final p = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final accent = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final tube = Path()
      ..moveTo(-18, -24)
      ..lineTo(-18, -10)
      ..quadraticBezierTo(-18, 4, -6, 4)
      ..quadraticBezierTo(6, 4, 6, -10)
      ..lineTo(6, -24)
      ..moveTo(-6, 4)
      ..lineTo(-6, 18)
      ..quadraticBezierTo(-6, 30, 8, 30)
      ..quadraticBezierTo(20, 30, 20, 18)
      ..lineTo(20, 12);

    canvas.drawPath(tube, p);
    canvas.drawCircle(
      const Offset(-18, -26),
      2.5,
      Paint()..color = accentColor,
    );
    canvas.drawCircle(
      const Offset(6, -26),
      2.5,
      Paint()..color = accentColor,
    );
    canvas.drawCircle(const Offset(20, 7), 5.5, accent);

    canvas.restore();
  }

  void _drawPillTablet(
    Canvas canvas,
    Offset center, {
    required double scale,
    required double angle,
    required Color strokeColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);

    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-22, -10, 44, 20),
      const Radius.circular(10),
    );

    canvas.drawRRect(
      rect,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    canvas.drawLine(
      const Offset(0, -10),
      const Offset(0, 10),
      Paint()
        ..color = strokeColor
        ..strokeWidth = 1.8,
    );

    canvas.restore();
  }

  void _drawPrescription(
    Canvas canvas,
    Offset center, {
    required double scale,
    required double angle,
    required Color strokeColor,
    required Color accentColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);

    final doc = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-18, -23, 36, 46),
      const Radius.circular(5),
    );

    canvas.drawRRect(
      doc,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final rxPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(-10, -13), const Offset(-10, -5), rxPaint);
    canvas.drawLine(const Offset(-10, -13), const Offset(-5, -9), rxPaint);
    canvas.drawLine(const Offset(-7, -9), const Offset(-4, -5), rxPaint);

    final linePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(-10, 3), const Offset(10, 3), linePaint);
    canvas.drawLine(const Offset(-10, 9), const Offset(8, 9), linePaint);
    canvas.drawLine(const Offset(-10, 15), const Offset(4, 15), linePaint);

    canvas.restore();
  }

  void _drawSyringe(
    Canvas canvas,
    Offset center, {
    required double scale,
    required double angle,
    required Color strokeColor,
    required Color accentColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);

    final bodyPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    final needlePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    canvas.drawRect(const Rect.fromLTWH(-12, -6, 24, 12), bodyPaint);

    canvas.drawLine(const Offset(-4, -6), const Offset(-4, -1), needlePaint);
    canvas.drawLine(const Offset(2, -6), const Offset(2, -1), needlePaint);
    canvas.drawLine(const Offset(8, -6), const Offset(8, -1), needlePaint);

    canvas.drawLine(const Offset(-12, 0), const Offset(-22, 0), bodyPaint);
    canvas.drawLine(const Offset(-22, -6), const Offset(-22, 6), bodyPaint);

    canvas.drawLine(const Offset(12, -3), const Offset(16, -3), bodyPaint);
    canvas.drawLine(const Offset(12, 3), const Offset(16, 3), bodyPaint);
    canvas.drawLine(const Offset(16, 0), const Offset(27, 0), needlePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WebClinicalBackgroundPainter oldDelegate) {
    return oldDelegate.ambientValue != ambientValue;
  }
}