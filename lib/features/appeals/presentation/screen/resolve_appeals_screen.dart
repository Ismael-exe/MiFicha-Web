import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

enum AppealStatus { pending, approved, rejected }

class SanctionAppealItem {
  final String id;
  final String patientName;
  final String patientEmail;
  final String specialtyName;
  final DateTime absenceDate;
  final DateTime sanctionExpiresAt;
  final String justification;
  final String evidenceLabel;
  final String? evidenceImageUrl;
  final AppealStatus status;
  final String? rejectionReason;

  const SanctionAppealItem({
    required this.id,
    required this.patientName,
    required this.patientEmail,
    required this.specialtyName,
    required this.absenceDate,
    required this.sanctionExpiresAt,
    required this.justification,
    required this.evidenceLabel,
    this.evidenceImageUrl,
    this.status = AppealStatus.pending,
    this.rejectionReason,
  });

  SanctionAppealItem copyWith({
    AppealStatus? status,
    String? rejectionReason,
  }) {
    return SanctionAppealItem(
      id: id,
      patientName: patientName,
      patientEmail: patientEmail,
      specialtyName: specialtyName,
      absenceDate: absenceDate,
      sanctionExpiresAt: sanctionExpiresAt,
      justification: justification,
      evidenceLabel: evidenceLabel,
      evidenceImageUrl: evidenceImageUrl,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}

class ResolveAppealsScreen extends StatefulWidget {
  const ResolveAppealsScreen({super.key});

  @override
  State<ResolveAppealsScreen> createState() => _ResolveAppealsScreenState();
}

class _ResolveAppealsScreenState extends State<ResolveAppealsScreen> {
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  AppealStatus? _statusFilter = AppealStatus.pending;
  String? _selectedId;

  final List<SanctionAppealItem> _appeals = [
    SanctionAppealItem(
      id: 'imp-101',
      patientName: 'Carla Mendoza Rojas',
      patientEmail: 'carla.mendoza@correo.com',
      specialtyName: 'Pediatría',
      absenceDate: DateTime(2026, 12, 2, 9, 30),
      sanctionExpiresAt: DateTime(2026, 12, 4, 9, 30),
      justification:
          'Hubo un bloqueo vehicular prolongado camino al centro médico y llegué 14 minutos después del llamado.',
      evidenceLabel: 'certificado_retraso_transporte.jpg',
    ),
    SanctionAppealItem(
      id: 'imp-102',
      patientName: 'Diego Vargas Quispe',
      patientEmail: 'diego.vargas@correo.com',
      specialtyName: 'Odontología',
      absenceDate: DateTime(2026, 12, 1, 15, 0),
      sanctionExpiresAt: DateTime(2026, 12, 3, 15, 0),
      justification:
          'Tuve una emergencia médica laboral imprevista y no pude avisar antes de que venciera la tolerancia.',
      evidenceLabel: 'boleta_emergencia_medica.png',
    ),
    SanctionAppealItem(
      id: 'imp-103',
      patientName: 'Sofía Paredes Limachi',
      patientEmail: 'sofia.paredes@correo.com',
      specialtyName: 'Medicina General',
      absenceDate: DateTime(2026, 11, 29, 10, 15),
      sanctionExpiresAt: DateTime(2026, 12, 1, 10, 15),
      justification: 'No escuché mi turno en sala de espera.',
      evidenceLabel: 'captura_turno.jpg',
      status: AppealStatus.rejected,
      rejectionReason:
          'La evidencia adjunta no justifica la inasistencia dentro del plazo de tolerancia.',
    ),
  ];

  List<SanctionAppealItem> get _filteredAppeals {
    if (_statusFilter == null) return _appeals;
    return _appeals.where((a) => a.status == _statusFilter).toList();
  }

  SanctionAppealItem? get _selectedAppeal {
    final list = _filteredAppeals;
    if (list.isEmpty) return null;
    if (_selectedId != null) {
      for (final item in list) {
        if (item.id == _selectedId) return item;
      }
    }
    return list.first;
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $h:$min';
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(msg),
        backgroundColor: isError ? AppColors.errorRed : _tealVibrant,
      ),
    );
  }

  void _approveAppeal(SanctionAppealItem item) {
    setState(() {
      final idx = _appeals.indexWhere((a) => a.id == item.id);
      if (idx != -1) {
        _appeals[idx] = item.copyWith(
          status: AppealStatus.approved,
          rejectionReason: null,
        );
      }
      _selectedId = null;
    });
    _showSnack('Impugnación aprobada para ${item.patientName}.');
  }

  Future<void> _rejectAppeal(SanctionAppealItem item) async {
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardTint,
        title: const Text('Rechazar Impugnación'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reasonCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Motivo de rechazo'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Ingresa un motivo' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      final idx = _appeals.indexWhere((a) => a.id == item.id);
      if (idx != -1) {
        _appeals[idx] = item.copyWith(
          status: AppealStatus.rejected,
          rejectionReason: reasonCtrl.text.trim(),
        );
      }
      _selectedId = null;
    });
    _showSnack('Impugnación rechazada para ${item.patientName}.', isError: true);
  }

  Widget _statusBadge(AppealStatus status) {
    final (label, color) = switch (status) {
      AppealStatus.pending => ('Pendiente', _amberAccent),
      AppealStatus.approved => ('Aprobada', _tealVibrant),
      AppealStatus.rejected => ('Rechazada', AppColors.errorRed),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredAppeals;
    final selected = _selectedAppeal;
    final pendingCount =
        _appeals.where((a) => a.status == AppealStatus.pending).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = width < 600;
        final isWide = width >= 900;
        final pad = isCompact ? 14.0 : 24.0;
        final listWidth = (width * 0.32).clamp(270.0, 360.0);

        final header = Container(
          width: double.infinity,
          padding: EdgeInsets.all(isCompact ? 16 : 22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navyPrimary, Color(0xFF134E4A), _tealVibrant],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Revisión de Sanciones · Gestión Administrativa',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: Color(0xFF99F6E4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Resolver Impugnación de Sanción',
                      style: TextStyle(
                        fontSize: isCompact ? 18 : 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Revisa justificaciones y evidencias de pacientes sancionados.',
                      style: TextStyle(
                        fontSize: isCompact ? 12.5 : 13.5,
                        color: const Color(0xFFE2E8F0),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _tealBright,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  '$pendingCount pendientes',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyPrimary,
                  ),
                ),
              ),
            ],
          ),
        );

        final filters = Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              (AppealStatus.pending, 'Pendientes'),
              (AppealStatus.approved, 'Aprobadas'),
              (AppealStatus.rejected, 'Rechazadas'),
              (null, 'Todas'),
            ].map((entry) {
              final active = _statusFilter == entry.$1;
              return ChoiceChip(
                label: Text(entry.$2),
                selected: active,
                selectedColor: _tealVibrant,
                backgroundColor: AppColors.surfaceWhite,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : AppColors.navyPrimary,
                ),
                onSelected: (_) => setState(() {
                  _statusFilter = entry.$1;
                  _selectedId = null;
                }),
              );
            }).toList(),
          ),
        );

        final listPanel = Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
          ),
          child: list.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text('No hay impugnaciones en este estado.'),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: list.map((item) {
                    final isSelected = selected?.id == item.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _selectedId = item.id),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? _tealBright.withValues(alpha: 0.14)
                                : AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? _tealVibrant
                                  : AppColors.navyPrimary.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.patientName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.navyPrimary,
                                      ),
                                    ),
                                  ),
                                  _statusBadge(item.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.specialtyName} · ${_formatDateTime(item.absenceDate)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.slateText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
        );

        final detailPanel = Container(
          width: double.infinity,
          padding: EdgeInsets.all(isCompact ? 16 : 22),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
          ),
          child: selected == null
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Selecciona una impugnación para ver el detalle.',
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selected.patientName,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navyPrimary,
                                ),
                              ),
                              Text(
                                '${selected.patientEmail} · ${selected.specialtyName}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.slateText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _statusBadge(selected.status),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _indigoAccent.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Inasistencia: ${_formatDateTime(selected.absenceDate)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _indigoAccent,
                            ),
                          ),
                          Text(
                            'Vence sanción: ${_formatDateTime(selected.sanctionExpiresAt)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.errorRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Justificación',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(selected.justification),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _tealVibrant.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.description_outlined,
                            color: _tealVibrant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(selected.evidenceLabel)),
                        ],
                      ),
                    ),
                    if (selected.rejectionReason != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Motivo de rechazo: ${selected.rejectionReason}',
                        style: const TextStyle(
                          color: AppColors.errorRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (selected.status == AppealStatus.pending) ...[
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _rejectAppeal(selected),
                            icon: const Icon(Icons.close_rounded),
                            label: const Text('Rechazar'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.errorRed,
                              side: const BorderSide(color: AppColors.errorRed),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => _approveAppeal(selected),
                            icon: const Icon(Icons.check_rounded),
                            label: const Text('Aprobar y Levantar Sanción'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _tealVibrant,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
        );

       return ColoredBox(
          color: _canvasTint,
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(pad, pad, pad, pad),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header,
                  const SizedBox(height: 16),
                  filters,
                  const SizedBox(height: 16),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: listWidth, child: listPanel),
                        const SizedBox(width: 18),
                        SizedBox(
                          width: (width - pad * 2 - listWidth - 18)
                              .clamp(260.0, double.infinity),
                          child: detailPanel,
                        ),
                      ],
                    )
                  else ...[
                    listPanel,
                    const SizedBox(height: 16),
                    detailPanel,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}