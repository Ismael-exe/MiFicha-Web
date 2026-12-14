import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

// Ajusta estas rutas según tu estructura:
import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';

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

class ServiceOption {
  final String id;
  final String name;

  const ServiceOption({required this.id, required this.name});
}

class SpecialtyMetricRow {
  final String serviceId;
  final String specialty;
  final int totalScheduled;
  final int attended;
  final int noShow;
  final int cancelled;
  final double avgWaitMinutes;

  const SpecialtyMetricRow({
    required this.serviceId,
    required this.specialty,
    required this.totalScheduled,
    required this.attended,
    required this.noShow,
    required this.cancelled,
    required this.avgWaitMinutes,
  });

  double get absenteeismRate {
    if (totalScheduled <= 0) return 0.0;
    return (noShow / totalScheduled) * 100.0;
  }
}

class QueuePositionForecast {
  final int queuePosition;
  final double predictedMinutes;

  const QueuePositionForecast({
    required this.queuePosition,
    required this.predictedMinutes,
  });
}

class AiForecastSummary {
  final String? modelLoadedFrom;
  final String predictionSource;
  final int? trainingSamples;
  final double? r2Score;
  final double? maeMinutes;
  final List<QueuePositionForecast> predictions;
  final List<String> bottleneckHours;

  const AiForecastSummary({
    required this.modelLoadedFrom,
    required this.predictionSource,
    required this.trainingSamples,
    required this.r2Score,
    required this.maeMinutes,
    required this.predictions,
    required this.bottleneckHours,
  });

  bool get isQueueBaseline => predictionSource == 'queue_baseline';
  bool get isUnavailable => predictionSource == 'unavailable';
}

class HospitalReportsScreen extends StatefulWidget {
  const HospitalReportsScreen({super.key});

  @override
  State<HospitalReportsScreen> createState() => _HospitalReportsScreenState();
}

class _HospitalReportsScreenState extends State<HospitalReportsScreen> {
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

  bool _isLoading = false;
  bool _isExporting = false;
  bool _isRetraining = false;

  String? _selectedServiceId;
  List<ServiceOption> _services = const [];

  int _totalIssuedTokens = 0;
  int _totalAttended = 0;
  int _totalAbsent = 0;
  int _totalCancelled = 0;
  double _absenteeismRatePct = 0.0;
  double _avgWaitMinutes = 0.0;
  double _mlPredictedWaitMinutes = 0.0;
  List<SpecialtyMetricRow> _metrics = const [];
  AiForecastSummary? _aiForecast;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadServices(),
      _loadReportSummary(),
    ]);
  }

  String _formatApiDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatShortDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  DateTimeRange get _effectiveDateRange {
    if (_datePreset == DateRangePreset.custom) {
      return _customRange;
    }
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    final start = end.subtract(Duration(days: _datePreset.days));
    return DateTimeRange(start: start, end: end);
  }

  String get _activePeriodLabel {
    final range = _effectiveDateRange;
    if (_datePreset == DateRangePreset.custom) {
      return '${_formatShortDate(range.start)} – ${_formatShortDate(range.end)}';
    }
    return '${_datePreset.label} (${_formatShortDate(range.start)} – ${_formatShortDate(range.end)})';
  }

  String _extractApiError(http.Response response, String fallback) {
    try {
      if (response.body.isEmpty) return '$fallback (${response.statusCode})';
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.isNotEmpty) return detail;
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map<String, dynamic> && first['msg'] != null) {
            return first['msg'].toString();
          }
        }
        if (decoded['message'] is String &&
            decoded['message'].toString().isNotEmpty) {
          return decoded['message'].toString();
        }
      }
    } catch (_) {}
    return '$fallback (${response.statusCode})';
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text(
            msg,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: isError ? AppColors.errorRed : _tealVibrant,
        ),
      );
  }

  Future<void> _loadServices() async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/services');
      final response = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 10));

      if (!mounted ||
          response.statusCode < 200 ||
          response.statusCode >= 300 ||
          response.body.isEmpty) {
        return;
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final rawList = decoded is List
          ? decoded
          : (decoded is Map<String, dynamic> && decoded['items'] is List
              ? decoded['items'] as List
              : const <dynamic>[]);

      final loaded = <ServiceOption>[];
      for (final item in rawList) {
        if (item is Map<String, dynamic>) {
          final id = item['id']?.toString().trim() ?? '';
          final name = item['nombre']?.toString().trim() ?? '';
          if (id.isNotEmpty && name.isNotEmpty) {
            loaded.add(ServiceOption(id: id, name: name));
          }
        }
      }

      if (mounted) {
        setState(() => _services = loaded);
      }
    } catch (_) {}
  }

  Future<void> _loadReportSummary() async {
    final range = _effectiveDateRange;
    final startStr = _formatApiDate(range.start);
    final endStr = _formatApiDate(range.end);

    final queryParams = <String, String>{
      'start_date': startStr,
      'end_date': endStr,
      'date_basis': 'target_date',
      if (_selectedServiceId != null && _selectedServiceId!.isNotEmpty)
        'service_id': _selectedServiceId!,
    };

    setState(() => _isLoading = true);
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/admin/reports/summary')
          .replace(queryParameters: queryParams);

      final response = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudo cargar el resumen gerencial'),
          isError: true,
        );
        return;
      }

      if (response.body.isEmpty) return;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return;

      final rawMetrics = decoded['metrics_by_specialty'];
      final parsedRows = <SpecialtyMetricRow>[];
      if (rawMetrics is List) {
        for (final item in rawMetrics) {
          if (item is! Map<String, dynamic>) continue;
          parsedRows.add(
            SpecialtyMetricRow(
              serviceId: item['service_id']?.toString() ?? '',
              specialty: item['service_name']?.toString() ?? '',
              totalScheduled: (item['total_tokens'] as num?)?.toInt() ?? 0,
              attended: (item['attended'] as num?)?.toInt() ?? 0,
              noShow: (item['absent'] as num?)?.toInt() ?? 0,
              cancelled: (item['cancelled'] as num?)?.toInt() ?? 0,
              avgWaitMinutes:
                  (item['avg_wait_time_minutes'] as num?)?.toDouble() ?? 0.0,
            ),
          );
        }
      }

      AiForecastSummary? parsedForecast;
      final rawForecast = decoded['ai_forecast'];
      if (rawForecast is Map<String, dynamic>) {
        final rawModelMetrics = rawForecast['model_metrics'];
        double? r2 = (rawForecast['r2_score'] as num?)?.toDouble();
        double? mae = (rawForecast['mae_minutes'] as num?)?.toDouble();
        if (rawModelMetrics is Map<String, dynamic>) {
          r2 ??= (rawModelMetrics['r2_score'] as num?)?.toDouble();
          mae ??= (rawModelMetrics['mae_minutes'] as num?)?.toDouble();
        }

        final rawSource = (rawForecast['prediction_source'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final predictionSource = rawSource.isNotEmpty ? rawSource : 'model';

        final trainingSamples =
            (rawForecast['training_samples'] as num?)?.toInt() ??
                (rawModelMetrics is Map<String, dynamic>
                    ? (rawModelMetrics['training_samples'] as num?)?.toInt()
                    : null);

        final preds = <QueuePositionForecast>[];
        final rawPreds = rawForecast['predicted_wait_times_by_position'];
        if (rawPreds is List) {
          for (final p in rawPreds) {
            if (p is Map<String, dynamic>) {
              preds.add(
                QueuePositionForecast(
                  queuePosition: (p['queue_position'] as num?)?.toInt() ?? 0,
                  predictedMinutes:
                      (p['predicted_minutes'] as num?)?.toDouble() ?? 0.0,
                ),
              );
            }
          }
        }

        final bottlenecks = <String>[];
        final rawBottlenecks = rawForecast['predicted_bottleneck_hours'];
        if (rawBottlenecks is List) {
          for (final b in rawBottlenecks) {
            final label = b?.toString().trim() ?? '';
            if (label.isNotEmpty) bottlenecks.add(label);
          }
        }

        parsedForecast = AiForecastSummary(
          modelLoadedFrom: rawForecast['model_loaded_from']?.toString(),
          predictionSource: predictionSource,
          trainingSamples: trainingSamples,
          r2Score: r2,
          maeMinutes: mae,
          predictions: preds,
          bottleneckHours: bottlenecks,
        );
      }

      setState(() {
        _totalIssuedTokens =
            (decoded['total_issued_tokens'] as num?)?.toInt() ?? 0;
        _totalAttended = (decoded['total_attended'] as num?)?.toInt() ?? 0;
        _totalAbsent = (decoded['total_absent'] as num?)?.toInt() ?? 0;
        _totalCancelled = (decoded['total_cancelled'] as num?)?.toInt() ?? 0;
        _absenteeismRatePct =
            (decoded['absenteeism_rate_percentage'] as num?)?.toDouble() ??
                0.0;
        _avgWaitMinutes =
            (decoded['avg_wait_time_minutes'] as num?)?.toDouble() ??
                (decoded['avg_historical_wait_time_minutes'] as num?)
                    ?.toDouble() ??
                0.0;
        _mlPredictedWaitMinutes =
            (decoded['ml_predicted_wait_time_minutes'] as num?)?.toDouble() ??
                0.0;
        _metrics = parsedRows;
        _aiForecast = parsedForecast;
      });
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error de conexión al consultar reportes.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _retrainModel() async {
    setState(() => _isRetraining = true);
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/admin/reports/retrain-model');
      final response = await http
          .post(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudo reentrenar el modelo'),
          isError: true,
        );
        return;
      }

      String msg = 'Modelo predictivo reentrenado exitosamente.';
      if (response.body.isNotEmpty) {
        try {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic>) {
            final serverMsg = decoded['message']?.toString().trim();
            final samples = decoded['training_samples'];
            if (serverMsg != null && serverMsg.isNotEmpty) {
              msg = samples != null
                  ? '$serverMsg ($samples muestras)'
                  : serverMsg;
            }
          }
        } catch (_) {}
      }

      _showSnack(msg);
      await _loadReportSummary();
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error de conexión al reentrenar el modelo.', isError: true);
    } finally {
      if (mounted) setState(() => _isRetraining = false);
    }
  }

  void _triggerWebDownload(Uint8List bytes, String filename) {
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(
        type:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = filename
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
  }

  Future<void> _exportExcel() async {
    final range = _effectiveDateRange;
    final startStr = _formatApiDate(range.start);
    final endStr = _formatApiDate(range.end);

    final queryParams = <String, String>{
      'start_date': startStr,
      'end_date': endStr,
      'date_basis': 'target_date',
      'format': 'xlsx',
      if (_selectedServiceId != null && _selectedServiceId!.isNotEmpty)
        'service_id': _selectedServiceId!,
    };

    setState(() => _isExporting = true);
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/admin/reports/export')
          .replace(queryParameters: queryParams);

      final response = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudo exportar el archivo Excel'),
          isError: true,
        );
        return;
      }

      final filename = 'report_${startStr}_$endStr.xlsx';
      _triggerWebDownload(response.bodyBytes, filename);
      _showSnack('Archivo $filename descargado correctamente.');
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error de conexión al exportar el Excel.', isError: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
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
      await _loadReportSummary();
    }
  }

  Widget _buildHeaderBanner({
    required bool isCompact,
    required double cardPadding,
    required double titleFontSize,
    required double bodyFontSize,
  }) {
    final retrainButton = _AnimatedBounceButton(
      onTap: _isRetraining ? () {} : _retrainModel,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 14 : 16,
          vertical: isCompact ? 12 : 14,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: const Color(0xFF99F6E4).withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isRetraining
                  ? Icons.hourglass_top_rounded
                  : Icons.model_training_rounded,
              size: 19,
              color: const Color(0xFF99F6E4),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _isRetraining ? 'Reentrenando...' : 'Reentrenar Modelo IA',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isCompact ? 13 : 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final exportButton = _AnimatedBounceButton(
      onTap: _isExporting ? () {} : _exportExcel,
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
            Icon(
              _isExporting
                  ? Icons.downloading_rounded
                  : Icons.download_rounded,
              size: 19,
              color: AppColors.navyPrimary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _isExporting ? 'Exportando...' : 'Exportar Excel (.xlsx)',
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
            constraints: const BoxConstraints(maxWidth: 540),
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
                  'Analiza atenciones, ausentismo, demanda por especialidad y pronóstico IA de tiempos de espera.',
                  style: TextStyle(
                    fontSize: bodyFontSize,
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              retrainButton,
              exportButton,
            ],
          ),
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
                  onTap: () {
                    setState(() => _datePreset = p);
                    _loadReportSummary();
                  },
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
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_services.isNotEmpty)
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _tealVibrant.withValues(alpha: 0.25),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      value: _selectedServiceId,
                      hint: const Text(
                        'Todas las especialidades',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyPrimary,
                        ),
                      ),
                      icon: const Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: _tealVibrant,
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navyPrimary,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Todas las especialidades'),
                        ),
                        ..._services.map(
                          (s) => DropdownMenuItem<String?>(
                            value: s.id,
                            child: Text(s.name),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() => _selectedServiceId = val);
                        _loadReportSummary();
                      },
                    ),
                  ),
                ),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Vista:',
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
        ],
      ),
    );
  }

  Widget _buildAiForecastCard(double cardPadding) {
    final forecast = _aiForecast;
    final isUnavailable = forecast?.isUnavailable ?? false;
    final isQueueBaseline = forecast?.isQueueBaseline ?? false;
    final predictions = isUnavailable
        ? const <QueuePositionForecast>[]
        : (forecast?.predictions ?? const <QueuePositionForecast>[]);
    final bottlenecks = forecast?.bottleneckHours ?? const <String>[];
    final r2Text = forecast?.r2Score != null
        ? forecast!.r2Score!.toStringAsFixed(2)
        : 'N/A';
    final maeText = forecast?.maeMinutes != null
        ? '${forecast!.maeMinutes!.toStringAsFixed(1)} min'
        : 'N/A';

    final (sourceLabel, sourceColor) = switch (forecast?.predictionSource) {
      'queue_baseline' => ('Estimación por ritmo de consulta', _amberAccent),
      'unavailable' => ('Sin historial suficiente', AppColors.slateText),
      _ => ('Modelo predictivo IA', _tealVibrant),
    };

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPadding),
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _indigoAccent.withValues(alpha: 0.24)),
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
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _indigoAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.auto_graph_rounded,
                      size: 19,
                      color: _indigoAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Pronóstico IA de Tiempos de Espera por Posición en Cola',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navyPrimary,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (forecast != null)
                    _MetricChip(
                      label: 'Origen',
                      value: sourceLabel,
                      color: sourceColor,
                    ),
                  if (forecast?.trainingSamples != null)
                    _MetricChip(
                      label: 'Muestras',
                      value: '${forecast!.trainingSamples}',
                      color: _tealVibrant,
                    ),
                  if (!isUnavailable)
                    _MetricChip(
                      label: isQueueBaseline
                          ? 'Pos. 1 (ritmo consulta)'
                          : 'Pos. 1 estimada',
                      value: '${_mlPredictedWaitMinutes.toStringAsFixed(1)} min',
                      color: _tealVibrant,
                    ),
                  _MetricChip(
                    label: 'MAE',
                    value: maeText,
                    color: _indigoAccent,
                  ),
                  _MetricChip(
                    label: 'R²',
                    value: r2Text,
                    color: _amberAccent,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isUnavailable)
            const Text(
              'Sin historial suficiente para proyectar tiempos de espera.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.slateText,
              ),
            )
          else if (predictions.isEmpty)
            const Text(
              'Sin pronósticos disponibles.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.slateText,
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: predictions.map((p) {
                return Container(
                  width: 150,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _indigoAccent.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Turno en Cola #${p.queuePosition}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.slateText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.predictedMinutes.toStringAsFixed(1)} min',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _indigoAccent,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          if (bottlenecks.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Franjas de mayor congestión:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyPrimary,
                  ),
                ),
                for (final slot in bottlenecks)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _amberAccent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _amberAccent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      slot,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _amberAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _metrics;
    final forecastUnavailable = _aiForecast?.isUnavailable ?? false;
    final forecastIsBaseline = _aiForecast?.isQueueBaseline ?? false;
    final waitKpiSubtitle = forecastUnavailable
        ? 'Pronóstico: Sin historial suficiente'
        : forecastIsBaseline
            ? 'Ritmo consulta pos. 1: ${_mlPredictedWaitMinutes.toStringAsFixed(1)} min'
            : 'IA pos. 1: ${_mlPredictedWaitMinutes.toStringAsFixed(1)} min';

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
        final innerWidth =
            (width - outerPadding * 2).clamp(240.0, double.infinity);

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
                            : 'Fichas atendidas',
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
                child: rows.isEmpty
                    ? const Center(
                        child: Text(
                          'Sin registros en el periodo seleccionado.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.slateText,
                          ),
                        ),
                      )
                    : CustomPaint(
                        painter: _BarReportPainter(
                          rows: rows,
                          reportType: _reportType,
                          primaryColor: _tealVibrant,
                          secondaryColor: _indigoAccent,
                          gridColor:
                              AppColors.navyPrimary.withValues(alpha: 0.1),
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
                        attended: _totalAttended,
                        noShow: _totalAbsent,
                        cancelled: _totalCancelled,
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
                          value: '$_totalAttended',
                        ),
                        const SizedBox(height: 10),
                        _LegendItem(
                          color: AppColors.errorRed,
                          label: 'No atendidas',
                          value: '$_totalAbsent',
                        ),
                        const SizedBox(height: 10),
                        _LegendItem(
                          color: _indigoAccent,
                          label: 'Canceladas',
                          value: '$_totalCancelled',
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
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No hay fichas emitidas en el rango de fechas o especialidad seleccionada.',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.slateText,
                      ),
                    ),
                  ),
                )
              else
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
                                : AppColors.surfaceWhite
                                    .withValues(alpha: 0.85),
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
                  // FilledButton(
                  //   onPressed: () {
                  //     ScaffoldMessenger.of(context).showSnackBar(
                  //       const SnackBar(content: Text('Botón de prueba pulsado')),
                  //     );
                  //   },
                  //   child: const Text('Prueba'),
                  // ),
                  if (_isLoading) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(
                      color: _tealVibrant,
                      backgroundColor: Colors.transparent,
                    ),
                  ],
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
                        value: '$_totalAttended',
                        subtitle: 'De $_totalIssuedTokens fichas emitidas',
                        accentColor: _tealVibrant,
                        icon: Icons.check_circle_outline_rounded,
                      ),
                      _KpiCard(
                        width: kpiCardWidth,
                        title: 'Índice de Ausentismo',
                        value: '${_absenteeismRatePct.toStringAsFixed(1)}%',
                        subtitle: '$_totalAbsent fichas marcadas No Atendido',
                        accentColor: AppColors.errorRed,
                        icon: Icons.person_off_outlined,
                      ),
                      _KpiCard(
                        width: kpiCardWidth,
                        title: 'Fichas Canceladas',
                        value: '$_totalCancelled',
                        subtitle: 'Canceladas por el usuario',
                        accentColor: _indigoAccent,
                        icon: Icons.event_busy_outlined,
                      ),
                      _KpiCard(
                        width: kpiCardWidth,
                        title: 'Tiempo Promedio Espera',
                        value: '${_avgWaitMinutes.toStringAsFixed(1)} min',
                        subtitle: waitKpiSubtitle,
                        accentColor: _amberAccent,
                        icon: Icons.schedule_rounded,
                      ),
                    ],
                  ),
                  SizedBox(height: sectionGap),
                  _buildAiForecastCard(cardPadding),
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

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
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
