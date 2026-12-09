import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

enum ReportType {
  bySpecialty('Atención por especialidad'),
  absenteeism('Índice de ausentismo'),
  waitTimes('Tiempos promedio');

  final String label;
  const ReportType(this.label);
}

enum DateRangePreset {
  last7Days('Últimos 7 días', 7),
  lastMonth('Último mes', 30),
  lastQuarter('Último trimestre', 90),
  custom('Personalizado', 0);

  final String label;
  final int days;
  const DateRangePreset(this.label, this.days);
}

class SpecialtyMetricRow {
  final String specialty;
  final int attended;
  final int noShow;
  final int cancelled;
  final double avgWaitMinutes;
  final double avgConsultMinutes;

  const SpecialtyMetricRow({
    required this.specialty,
    required this.attended,
    required this.noShow,
    required this.cancelled,
    required this.avgWaitMinutes,
    required this.avgConsultMinutes,
  });

  int get totalScheduled => attended + noShow + cancelled;

  double get absenteeismRate {
    final base = attended + noShow;
    if (base == 0) return 0;
    return (noShow / base) * 100.0;
  }

  SpecialtyMetricRow scaled(double factor) {
    return SpecialtyMetricRow(
      specialty: specialty,
      attended: (attended * factor).round(),
      noShow: (noShow * factor).round(),
      cancelled: (cancelled * factor).round(),
      avgWaitMinutes: double.parse(
        (avgWaitMinutes * (0.9 + factor * 0.1)).toStringAsFixed(1),
      ),
      avgConsultMinutes: avgConsultMinutes,
    );
  }
}

class HospitalReportsScreen extends StatefulWidget {
  const HospitalReportsScreen({super.key});

  @override
  State<HospitalReportsScreen> createState() => _HospitalReportsScreenState();
}

class _HospitalReportsScreenState extends State<HospitalReportsScreen> {
  // Paleta viva y con contraste sobre AppColors (misma de DoctorAgendaScreen)
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  ReportType _reportType = ReportType.bySpecialty;
  DateRangePreset _datePreset = DateRangePreset.lastMonth;
  DateTimeRange _customRange = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 30)),
    end: DateTime.now(),
  );

  // TODO [BACKEND]: Obtener métricas agregadas desde GET /api/v1/reports/hospital
  // enviando startDate, endDate y reportType calculados en PostgreSQL.
  static const List<SpecialtyMetricRow> _baseMonthlyMetrics = [
    SpecialtyMetricRow(
      specialty: 'Pediatría',
      attended: 248,
      noShow: 19,
      cancelled: 22,
      avgWaitMinutes: 14.5,
      avgConsultMinutes: 18.0,
    ),
    SpecialtyMetricRow(
      specialty: 'Odontología',
      attended: 186,
      noShow: 24,
      cancelled: 15,
      avgWaitMinutes: 18.2,
      avgConsultMinutes: 25.0,
    ),
    SpecialtyMetricRow(
      specialty: 'Medicina General',
      attended: 312,
      noShow: 29,
      cancelled: 31,
      avgWaitMinutes: 16.0,
      avgConsultMinutes: 15.0,
    ),
    SpecialtyMetricRow(
      specialty: 'Cardiología',
      attended: 114,
      noShow: 8,
      cancelled: 9,
      avgWaitMinutes: 21.4,
      avgConsultMinutes: 22.0,
    ),
  ];

  double get _rangeScaleFactor {
    return switch (_datePreset) {
      DateRangePreset.last7Days => 0.25,
      DateRangePreset.lastMonth => 1.0,
      DateRangePreset.lastQuarter => 2.85,
      DateRangePreset.custom => (() {
          final days = math.max(1, _customRange.duration.inDays);
          return (days / 30.0).clamp(0.1, 6.0);
        })(),
    };
  }

  List<SpecialtyMetricRow> get _metrics {
    final factor = _rangeScaleFactor;
    return _baseMonthlyMetrics.map((m) => m.scaled(factor)).toList();
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: _customRange,
    );
    if (picked != null) {
      setState(() {
        _customRange = picked;
        _datePreset = DateRangePreset.custom;
      });
    }
  }

  String _formatShortDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  String get _activePeriodLabel {
    if (_datePreset == DateRangePreset.custom) {
      return '${_formatShortDate(_customRange.start)} – ${_formatShortDate(_customRange.end)}';
    }
    final end = DateTime.now();
    final start = end.subtract(Duration(days: _datePreset.days));
    return '${_datePreset.label} (${_formatShortDate(start)} – ${_formatShortDate(end)})';
  }

  void _notifyExportPlaceholder() {
    // TODO [BACKEND]: Solicitar exportación consolidada (CSV / PDF) al backend.
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text(
            'Reporte "${_reportType.label}" (${_activePeriodLabel}) listo para exportar desde backend.',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: _tealVibrant,
        ),
      );
  }

  Widget _buildHeaderBanner({
    required bool isCompact,
    required double cardPadding,
    required double titleFontSize,
    required double bodyFontSize,
  }) {
    final exportButton = _AnimatedBounceButton(
      onTap: _notifyExportPlaceholder,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 14 : 18,
          vertical: isCompact ? 12 : 14,
        ),
        decoration: BoxDecoration(
          color: _tealBright,
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.download_rounded,
              size: 19,
              color: AppColors.navyPrimary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Exportar Resumen',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isCompact ? 13 : 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPadding),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.navyPrimary,
            Color(0xFF134E4A),
            _tealVibrant,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Indicadores y Analítica · Gestión Hospitalaria',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Color(0xFF99F6E4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Reportes Estadísticos de Gestión Hospitalaria',
                  style: TextStyle(
                    fontSize: titleFontSize,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Analiza atenciones, ausentismo, demanda por especialidad y tiempos promedio de espera.',
                  style: TextStyle(
                    fontSize: bodyFontSize,
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
              ],
            ),
          ),
          exportButton,
        ],
      ),
    );
  }

  Widget _buildFilterBar(bool isCompact) {
    final presets = [
      DateRangePreset.last7Days,
      DateRangePreset.lastMonth,
      DateRangePreset.lastQuarter,
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Periodo:',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyPrimary,
                ),
              ),
              for (final p in presets)
                _FilterPillButton(
                  label: p.label,
                  selected: _datePreset == p,
                  onTap: () => setState(() => _datePreset = p),
                ),
              _AnimatedBounceButton(
                onTap: _pickCustomRange,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _datePreset == DateRangePreset.custom
                        ? _indigoAccent
                        : AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _datePreset == DateRangePreset.custom
                          ? _indigoAccent
                          : _indigoAccent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.date_range_rounded,
                        size: 15,
                        color: _datePreset == DateRangePreset.custom
                            ? Colors.white
                            : _indigoAccent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _datePreset == DateRangePreset.custom
                            ? _activePeriodLabel
                            : 'Rango personalizado',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _datePreset == DateRangePreset.custom
                              ? Colors.white
                              : AppColors.navyPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Tipo de reporte:',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyPrimary,
                ),
              ),
              for (final t in ReportType.values)
                _FilterPillButton(
                  label: t.label,
                  selected: _reportType == t,
                  onTap: () => setState(() => _reportType = t),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _metrics;
    final totalAttended = rows.fold<int>(0, (acc, r) => acc + r.attended);
    final totalNoShow = rows.fold<int>(0, (acc, r) => acc + r.noShow);
    final totalCancelled = rows.fold<int>(0, (acc, r) => acc + r.cancelled);
    final overallAbsenteeism = (totalAttended + totalNoShow) == 0
        ? 0.0
        : (totalNoShow / (totalAttended + totalNoShow)) * 100.0;
    final avgWait = rows.isEmpty
        ? 0.0
        : rows.fold<double>(0, (acc, r) => acc + r.avgWaitMinutes) / rows.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = width < 600;
        final isWideCharts = width >= 880;
        final outerPadding = isCompact ? 14.0 : (width < 900 ? 20.0 : 26.0);
        final sectionGap = isCompact ? 14.0 : (width < 900 ? 16.0 : 18.0);
        final cardPadding = isCompact ? 16.0 : (width < 900 ? 20.0 : 22.0);
        final titleFontSize = isCompact ? 18.0 : (width < 900 ? 20.0 : 22.0);
        final bodyFontSize = isCompact ? 12.5 : (width < 900 ? 13.0 : 13.5);
        final innerWidth = (width - outerPadding * 2).clamp(240.0, double.infinity);

        final kpiCardWidth = innerWidth > 900
            ? (innerWidth - 36) / 4
            : (innerWidth >= 520 ? (innerWidth - 12) / 2 : innerWidth);

        final barCard = Container(
          width: double.infinity,
          padding: EdgeInsets.all(cardPadding),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
            boxShadow: [
              BoxShadow(
                color: AppColors.navyPrimary.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    'Gráfico de Barras — ${_reportType.label}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navyPrimary,
                    ),
                  ),
                  Text(
                    _reportType == ReportType.waitTimes
                        ? 'Minutos'
                        : _reportType == ReportType.absenteeism
                            ? '% Ausentismo'
                            : 'Cantidad de fichas',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slateText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 220,
                width: double.infinity,
                child: CustomPaint(
                  painter: _BarReportPainter(
                    rows: rows,
                    reportType: _reportType,
                    primaryColor: _tealVibrant,
                    secondaryColor: _indigoAccent,
                    gridColor: AppColors.navyPrimary.withValues(alpha: 0.1),
                    labelColor: AppColors.slateText,
                  ),
                ),
              ),
            ],
          ),
        );

        final pieCard = Container(
          width: double.infinity,
          padding: EdgeInsets.all(cardPadding),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
            boxShadow: [
              BoxShadow(
                color: AppColors.navyPrimary.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Distribución Consolidada',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CustomPaint(
                      painter: _PieSummaryPainter(
                        attended: totalAttended,
                        noShow: totalNoShow,
                        cancelled: totalCancelled,
                        attendedColor: _tealVibrant,
                        noShowColor: AppColors.errorRed,
                        cancelledColor: _indigoAccent,
                        holeColor: _cardTint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LegendItem(
                          color: _tealVibrant,
                          label: 'Atendidas',
                          value: '$totalAttended',
                        ),
                        const SizedBox(height: 10),
                        _LegendItem(
                          color: AppColors.errorRed,
                          label: 'No atendidas',
                          value: '$totalNoShow',
                        ),
                        const SizedBox(height: 10),
                        _LegendItem(
                          color: _indigoAccent,
                          label: 'Canceladas',
                          value: '$totalCancelled',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        final tableCard = Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
            boxShadow: [
              BoxShadow(
                color: AppColors.navyPrimary.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Detalle Analítico por Especialidad',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: (innerWidth - 32).clamp(680.0, double.infinity),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _tealVibrant.withValues(alpha: 0.16),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: DataTable(
                        columnSpacing: 22,
                        horizontalMargin: 18,
                        headingRowHeight: 48,
                        dataRowMinHeight: 52,
                        dataRowMaxHeight: 58,
                        dividerThickness: 0.8,
                        headingRowColor: WidgetStateProperty.all(
                          _tealVibrant.withValues(alpha: 0.09),
                        ),
                        headingTextStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          letterSpacing: 0.2,
                          color: AppColors.navyPrimary,
                        ),
                        dataRowColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.hovered)
                              ? _tealBright.withValues(alpha: 0.08)
                              : AppColors.surfaceWhite.withValues(alpha: 0.85),
                        ),
                        columns: const [
                          DataColumn(label: Text('Especialidad')),
                          DataColumn(label: Text('Total Fichas')),
                          DataColumn(label: Text('Atendidas')),
                          DataColumn(label: Text('No Atendidas')),
                          DataColumn(label: Text('Canceladas')),
                          DataColumn(label: Text('% Ausentismo')),
                          DataColumn(label: Text('Espera Prom.')),
                        ],
                        rows: rows.map((r) {
                          return DataRow(
                            cells: [
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: _tealBright,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      r.specialty,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.navyPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DataCell(Text('${r.totalScheduled}')),
                              DataCell(
                                Text(
                                  '${r.attended}',
                                  style: const TextStyle(
                                    color: _tealVibrant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '${r.noShow}',
                                  style: const TextStyle(
                                    color: AppColors.errorRed,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(Text('${r.cancelled}')),
                              DataCell(
                                Text(
                                  '${r.absenteeismRate.toStringAsFixed(1)}%',
                                ),
                              ),
                              DataCell(
                                Text(
                                  '${r.avgWaitMinutes.toStringAsFixed(1)} min',
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        return ColoredBox(
          color: _canvasTint,
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(outerPadding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderBanner(
                    isCompact: isCompact,
                    cardPadding: cardPadding,
                    titleFontSize: titleFontSize,
                    bodyFontSize: bodyFontSize,
                  ),
                  SizedBox(height: sectionGap),
                  _buildFilterBar(isCompact),
                  SizedBox(height: sectionGap),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _KpiCard(
                        width: kpiCardWidth,
                        title: 'Fichas Atendidas',
                        value: '$totalAttended',
                        subtitle: _activePeriodLabel,
                        accentColor: _tealVibrant,
                        icon: Icons.check_circle_outline_rounded,
                      ),
                      _KpiCard(
                        width: kpiCardWidth,
                        title: 'Índice de Ausentismo',
                        value: '${overallAbsenteeism.toStringAsFixed(1)}%',
                        subtitle: '$totalNoShow fichas marcadas No Atendido',
                        accentColor: AppColors.errorRed,
                        icon: Icons.person_off_outlined,
                      ),
                      _KpiCard(
                        width: kpiCardWidth,
                        title: 'Fichas Canceladas',
                        value: '$totalCancelled',
                        subtitle: 'Cancelaciones previas a consulta',
                        accentColor: _indigoAccent,
                        icon: Icons.event_busy_outlined,
                      ),
                      _KpiCard(
                        width: kpiCardWidth,
                        title: 'Tiempo Promedio Espera',
                        value: '${avgWait.toStringAsFixed(1)} min',
                        subtitle: 'Desde llamado hasta inicio clínico',
                        accentColor: _amberAccent,
                        icon: Icons.schedule_rounded,
                      ),
                    ],
                  ),
                  SizedBox(height: sectionGap),
                  if (isWideCharts)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: (innerWidth * 0.58 - sectionGap / 2)
                              .clamp(280.0, double.infinity),
                          child: barCard,
                        ),
                        SizedBox(width: sectionGap),
                        SizedBox(
                          width: (innerWidth * 0.42 - sectionGap / 2)
                              .clamp(260.0, double.infinity),
                          child: pieCard,
                        ),
                      ],
                    )
                  else ...[
                    barCard,
                    SizedBox(height: sectionGap),
                    pieCard,
                  ],
                  SizedBox(height: sectionGap),
                  tableCard,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);

  final double width;
  final String title;
  final String value;
  final String subtitle;
  final Color accentColor;
  final IconData icon;

  const _KpiCard({
    required this.width,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.accentColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _cardTint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: AppColors.navyPrimary.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.slateText,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: accentColor),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.navyPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.slateText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final String value;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.slateText,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navyPrimary,
          ),
        ),
      ],
    );
  }
}

class _BarReportPainter extends CustomPainter {
  final List<SpecialtyMetricRow> rows;
  final ReportType reportType;
  final Color primaryColor;
  final Color secondaryColor;
  final Color gridColor;
  final Color labelColor;

  _BarReportPainter({
    required this.rows,
    required this.reportType,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gridColor,
    required this.labelColor,
  });

  double _valueFor(SpecialtyMetricRow row) {
    return switch (reportType) {
      ReportType.bySpecialty => row.attended.toDouble(),
      ReportType.absenteeism => row.absenteeismRate,
      ReportType.waitTimes => row.avgWaitMinutes,
    };
  }

  String _formatValue(double v) {
    return switch (reportType) {
      ReportType.bySpecialty => v.round().toString(),
      ReportType.absenteeism => '${v.toStringAsFixed(1)}%',
      ReportType.waitTimes => '${v.toStringAsFixed(1)}m',
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (rows.isEmpty) return;

    const topPad = 24.0;
    const bottomPad = 32.0;
    const leftPad = 12.0;
    const rightPad = 12.0;

    final chartHeight = math.max(40.0, size.height - topPad - bottomPad);
    final chartWidth = math.max(40.0, size.width - leftPad - rightPad);

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 3; i++) {
      final y = topPad + (chartHeight / 3) * i;
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartWidth, y),
        gridPaint,
      );
    }

    final values = rows.map(_valueFor).toList();
    final maxVal = math.max(1.0, values.reduce(math.max) * 1.18);

    final slotWidth = chartWidth / rows.length;
    final barWidth = math.min(54.0, slotWidth * 0.45);

    for (int i = 0; i < rows.length; i++) {
      final val = values[i];
      final barHeight = (val / maxVal) * chartHeight;
      final centerX = leftPad + slotWidth * i + slotWidth / 2;
      final barTop = topPad + chartHeight - barHeight;

      final barRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          centerX - barWidth / 2,
          barTop,
          barWidth,
          barHeight,
        ),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );

      final color = switch (reportType) {
        ReportType.bySpecialty => primaryColor,
        ReportType.absenteeism => AppColors.errorRed.withValues(alpha: 0.85),
        ReportType.waitTimes => secondaryColor,
      };

      canvas.drawRRect(barRect, Paint()..color = color);

      final valPainter = TextPainter(
        text: TextSpan(
          text: _formatValue(val),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: secondaryColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      valPainter.paint(
        canvas,
        Offset(centerX - valPainter.width / 2, math.max(2.0, barTop - 16)),
      );

      final namePainter = TextPainter(
        text: TextSpan(
          text: rows[i].specialty,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth - 6);
      namePainter.paint(
        canvas,
        Offset(centerX - namePainter.width / 2, topPad + chartHeight + 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarReportPainter oldDelegate) {
    return oldDelegate.reportType != reportType || oldDelegate.rows != rows;
  }
}

class _PieSummaryPainter extends CustomPainter {
  final int attended;
  final int noShow;
  final int cancelled;
  final Color attendedColor;
  final Color noShowColor;
  final Color cancelledColor;
  final Color holeColor;

  _PieSummaryPainter({
    required this.attended,
    required this.noShow,
    required this.cancelled,
    required this.attendedColor,
    required this.noShowColor,
    required this.cancelledColor,
    required this.holeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = attended + noShow + cancelled;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);

    if (total <= 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = AppColors.borderSubtle,
      );
      return;
    }

    final slices = [
      (attended.toDouble() / total, attendedColor),
      (noShow.toDouble() / total, noShowColor),
      (cancelled.toDouble() / total, cancelledColor),
    ];

    double startAngle = -math.pi / 2;
    for (final (fraction, color) in slices) {
      if (fraction <= 0) continue;
      final sweep = fraction * 2 * math.pi;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        true,
        Paint()..color = color,
      );
      startAngle += sweep;
    }

    canvas.drawCircle(
      center,
      radius * 0.52,
      Paint()..color = holeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _PieSummaryPainter oldDelegate) {
    return oldDelegate.attended != attended ||
        oldDelegate.noShow != noShow ||
        oldDelegate.cancelled != cancelled;
  }
}

class _FilterPillButton extends StatefulWidget {
  const _FilterPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterPillButton> createState() => _FilterPillButtonState();
}

class _FilterPillButtonState extends State<_FilterPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF0F766E);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: widget.selected
                ? activeColor
                : (_hovered
                    ? activeColor.withValues(alpha: 0.12)
                    : AppColors.surfaceWhite),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.selected
                  ? activeColor
                  : activeColor.withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: widget.selected ? Colors.white : AppColors.navyPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedBounceButton extends StatefulWidget {
  const _AnimatedBounceButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_AnimatedBounceButton> createState() => _AnimatedBounceButtonState();
}

class _AnimatedBounceButtonState extends State<_AnimatedBounceButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.96 : (_hovered ? 1.025 : 1.0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}