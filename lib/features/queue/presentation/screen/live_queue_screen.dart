import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

enum TicketQueueStatus { waiting, attending, attended, noShow }

class PatientQueueTicket {
  final String ticketCode;
  final String patientName;
  final String specialty;
  final String scheduledTime;
  final TicketQueueStatus status;
  final DateTime? calledAt;

  const PatientQueueTicket({
    required this.ticketCode,
    required this.patientName,
    required this.specialty,
    required this.scheduledTime,
    this.status = TicketQueueStatus.waiting,
    this.calledAt,
  });

  PatientQueueTicket copyWith({
    TicketQueueStatus? status,
    DateTime? calledAt,
  }) {
    return PatientQueueTicket(
      ticketCode: ticketCode,
      patientName: patientName,
      specialty: specialty,
      scheduledTime: scheduledTime,
      status: status ?? this.status,
      calledAt: calledAt ?? this.calledAt,
    );
  }
}

class _ResponsiveSpec {
  final double screenWidth;
  final double outerPadding;
  final double sectionGap;
  final double cardPadding;
  final double titleFontSize;
  final double bodyFontSize;

  const _ResponsiveSpec._({
    required this.screenWidth,
    required this.outerPadding,
    required this.sectionGap,
    required this.cardPadding,
    required this.titleFontSize,
    required this.bodyFontSize,
  });

  factory _ResponsiveSpec.fromWidth(double width) {
    if (width < 600) {
      return _ResponsiveSpec._(
        screenWidth: width,
        outerPadding: 14,
        sectionGap: 14,
        cardPadding: 16,
        titleFontSize: 18,
        bodyFontSize: 12.5,
      );
    }
    if (width < 900) {
      return _ResponsiveSpec._(
        screenWidth: width,
        outerPadding: 20,
        sectionGap: 16,
        cardPadding: 20,
        titleFontSize: 20,
        bodyFontSize: 13,
      );
    }
    return _ResponsiveSpec._(
      screenWidth: width,
      outerPadding: 26,
      sectionGap: 18,
      cardPadding: 22,
      titleFontSize: 22,
      bodyFontSize: 13.5,
    );
  }

  bool get isCompact => screenWidth < 600;
  bool get isWide => screenWidth >= 900;
  bool get stackActionButtons => screenWidth < 420;
}

class LiveQueueScreen extends StatefulWidget {
  const LiveQueueScreen({super.key});

  @override
  State<LiveQueueScreen> createState() => _LiveQueueScreenState();
}

class _LiveQueueScreenState extends State<LiveQueueScreen> {
  static const int _toleranceSeconds = 10 * 60; // RN-06: 10 minutos estrictos

  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  Timer? _ticker;
  int _remainingToleranceSeconds = _toleranceSeconds;

  // TODO [BACKEND]: Cargar cola diaria en tiempo real desde GET /api/v1/queue/live
  final List<PatientQueueTicket> _tickets = [
    const PatientQueueTicket(
      ticketCode: 'PED-01',
      patientName: 'Mateo Rojas Siles',
      specialty: 'Pediatría',
      scheduledTime: '08:00',
    ),
    const PatientQueueTicket(
      ticketCode: 'PED-02',
      patientName: 'Camila Paz Hurtado',
      specialty: 'Pediatría',
      scheduledTime: '08:15',
    ),
    const PatientQueueTicket(
      ticketCode: 'PED-03',
      patientName: 'Lucas Aramayo Coca',
      specialty: 'Pediatría',
      scheduledTime: '08:30',
    ),
    const PatientQueueTicket(
      ticketCode: 'PED-04',
      patientName: 'Valentina Ribera Soliz',
      specialty: 'Pediatría',
      scheduledTime: '08:45',
    ),
  ];

  final List<String> _recentEvents = [];

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  PatientQueueTicket? get _currentAttending {
    for (final t in _tickets) {
      if (t.status == TicketQueueStatus.attending) return t;
    }
    return null;
  }

  List<PatientQueueTicket> get _waitingTickets {
    return _tickets
        .where((t) => t.status == TicketQueueStatus.waiting)
        .toList();
  }

  bool get _toleranceExpired => _remainingToleranceSeconds <= 0;

  void _startToleranceTimer() {
    _ticker?.cancel();
    _remainingToleranceSeconds = _toleranceSeconds;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_currentAttending == null) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_remainingToleranceSeconds > 0) {
          _remainingToleranceSeconds--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  String _formatCountdown(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final mins = (safe ~/ 60).toString().padLeft(2, '0');
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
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

  void _callNextPatient() {
    if (_currentAttending != null) return;
    final waiting = _waitingTickets;
    if (waiting.isEmpty) {
      _showSnack('No hay más pacientes en espera para hoy.', isError: true);
      return;
    }

    final nextTicket = waiting.first;
    // TODO [BACKEND]: POST /api/v1/queue/${nextTicket.ticketCode}/call (estado -> Atendiendo)
    setState(() {
      final idx = _tickets.indexWhere(
        (t) => t.ticketCode == nextTicket.ticketCode,
      );
      if (idx != -1) {
        _tickets[idx] = nextTicket.copyWith(
          status: TicketQueueStatus.attending,
          calledAt: DateTime.now(),
        );
      }
      _recentEvents.insert(
        0,
        'Llamado turno ${nextTicket.ticketCode} (${nextTicket.patientName}) — tolerancia 10 min iniciada.',
      );
    });

    _startToleranceTimer();
    _showSnack('Llamando a ${nextTicket.patientName} (${nextTicket.ticketCode}).');
  }

  void _markAttended() {
    final current = _currentAttending;
    if (current == null) return;

    _ticker?.cancel();
    // TODO [BACKEND]: POST /api/v1/queue/${current.ticketCode}/attend (estado -> Atendido)
    setState(() {
      final idx = _tickets.indexWhere(
        (t) => t.ticketCode == current.ticketCode,
      );
      if (idx != -1) {
        _tickets[idx] = current.copyWith(status: TicketQueueStatus.attended);
      }
      _remainingToleranceSeconds = _toleranceSeconds;
      _recentEvents.insert(
        0,
        'Turno ${current.ticketCode} (${current.patientName}) marcado como Atendido.',
      );
    });

    _showSnack('Atención concluida para ${current.patientName}.');
  }

  void _markNoShowAndSanction() {
    final current = _currentAttending;
    if (current == null) return;

    _ticker?.cancel();
    final expiresAt = DateTime.now().add(const Duration(hours: 48));
    final expLabel =
        '${expiresAt.day.toString().padLeft(2, '0')}/${expiresAt.month.toString().padLeft(2, '0')}/${expiresAt.year} ${expiresAt.hour.toString().padLeft(2, '0')}:${expiresAt.minute.toString().padLeft(2, '0')}';

    // TODO [BACKEND]: POST /api/v1/queue/${current.ticketCode}/no-show
    // CU-08 + RN-07: Registra "No Atendido", aplica suspensión de 48h (2 días)
    // y envía notificación push al solicitante.
    setState(() {
      final idx = _tickets.indexWhere(
        (t) => t.ticketCode == current.ticketCode,
      );
      if (idx != -1) {
        _tickets[idx] = current.copyWith(status: TicketQueueStatus.noShow);
      }
      _remainingToleranceSeconds = _toleranceSeconds;
      _recentEvents.insert(
        0,
        'No Atendido: ${current.ticketCode} (${current.patientName}). Sanción automática de 2 días hasta $expLabel.',
      );
    });

    _showSnack(
      'Inasistencia registrada para ${current.patientName}. Sanción de 2 días aplicada (CU-08).',
      isError: true,
    );
  }

  Widget _buildHeaderBanner(_ResponsiveSpec spec) {
    final iconBox = Container(
      width: spec.isCompact ? 40 : 46,
      height: spec.isCompact ? 40 : 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _tealBright.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF99F6E4).withValues(alpha: 0.45),
        ),
      ),
      child: Icon(
        Icons.monitor_heart_rounded,
        color: const Color(0xFF99F6E4),
        size: spec.isCompact ? 20 : 24,
      ),
    );

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CONSULTORIO EN VIVO · CONTROL DE TURNOS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: Color(0xFF99F6E4),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Atención en Vivo y Control de Cola',
          style: TextStyle(
            fontSize: spec.titleFontSize,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Llama turnos, registra atenciones y aplica sanción automática de 2 días si vence la tolerancia de 10 minutos.',
          style: TextStyle(
            fontSize: spec.bodyFontSize,
            color: const Color(0xFFE2E8F0),
          ),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(spec.cardPadding),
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
      child: spec.isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                iconBox,
                const SizedBox(height: 12),
                textBlock,
              ],
            )
          : Row(
              children: [
                iconBox,
                const SizedBox(width: 14),
                Expanded(child: textBlock),
              ],
            ),
    );
  }

  Widget _buildActivePanel(
    _ResponsiveSpec spec,
    PatientQueueTicket? current,
    List<PatientQueueTicket> waiting,
  ) {
    final attendedButton = _PressScaleButton(
      onTap: _markAttended,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_tealVibrant, _tealBright],
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 19,
            ),
            SizedBox(width: 7),
            Flexible(
              child: Text(
                'Atendido',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final noShowButton = _PressScaleButton(
      onTap: _markNoShowAndSanction,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.errorRed.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.errorRed,
            width: 1.4,
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_off_outlined,
              color: AppColors.errorRed,
              size: 19,
            ),
            SizedBox(width: 7),
            Flexible(
              child: Text(
                'No Atendido',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.errorRed,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(spec.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Text(
                  'Turno Actual en Consultorio',
                  style: TextStyle(
                    fontSize: spec.isCompact ? 15.5 : 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: current != null
                        ? _tealVibrant.withValues(alpha: 0.15)
                        : _indigoAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: current != null
                              ? _tealBright
                              : _indigoAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        current != null ? 'Atendiendo' : 'En espera',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: current != null
                              ? _tealVibrant
                              : _indigoAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (current == null) ...[
              Container(
                padding: EdgeInsets.all(spec.isCompact ? 16 : 22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.surfaceWhite,
                      _tealBright.withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _tealVibrant.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _tealVibrant.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.campaign_rounded,
                        size: 32,
                        color: _tealVibrant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ningún paciente está siendo atendido en este momento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navyPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _indigoAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Pacientes en espera: ${waiting.length}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _indigoAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _PressScaleButton(
                onTap: waiting.isEmpty ? null : _callNextPatient,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    gradient: waiting.isEmpty
                        ? null
                        : const LinearGradient(
                            colors: [_tealVibrant, _tealBright],
                          ),
                    color: waiting.isEmpty
                        ? AppColors.slateText.withValues(alpha: 0.25)
                        : null,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: waiting.isEmpty
                        ? null
                        : [
                            BoxShadow(
                              color: _tealVibrant.withValues(alpha: 0.25),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.volume_up_rounded,
                        color: waiting.isEmpty
                            ? AppColors.slateText
                            : Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Llamar Siguiente / Atendiendo',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: spec.isCompact ? 13 : 14,
                            fontWeight: FontWeight.w800,
                            color: waiting.isEmpty
                                ? AppColors.slateText
                                : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              Container(
                padding: EdgeInsets.all(spec.isCompact ? 14 : 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.surfaceWhite,
                      _tealBright.withValues(alpha: 0.1),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _tealVibrant.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _tealVibrant,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Ficha ${current.ticketCode}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _indigoAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Hora: ${current.scheduledTime}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _indigoAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      current.patientName,
                      style: TextStyle(
                        fontSize: spec.isCompact ? 18 : 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Especialidad: ${current.specialty}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.slateText,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _toleranceExpired
                            ? AppColors.errorRed.withValues(alpha: 0.1)
                            : _amberAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _toleranceExpired
                              ? AppColors.errorRed.withValues(alpha: 0.35)
                              : _amberAccent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          const Text(
                            'Tolerancia de llegada:',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navyPrimary,
                            ),
                          ),
                          Text(
                            _toleranceExpired
                                ? 'Vencida (00:00)'
                                : _formatCountdown(
                                    _remainingToleranceSeconds,
                                  ),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: _toleranceExpired
                                  ? AppColors.errorRed
                                  : _amberAccent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_toleranceExpired) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => setState(
                            () => _remainingToleranceSeconds = 0,
                          ),
                          child: const Text(
                            'Simular vencimiento de 10 min',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _indigoAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (spec.stackActionButtons) ...[
                attendedButton,
                const SizedBox(height: 10),
                noShowButton,
              ] else
                Row(
                  children: [
                    Expanded(child: attendedButton),
                    const SizedBox(width: 12),
                    Expanded(child: noShowButton),
                  ],
                ),
            ],

            if (_recentEvents.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'Registro Reciente',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ..._recentEvents.take(5).map(
                    (event) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '• $event',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.slateText,
                        ),
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQueuePanel(
    _ResponsiveSpec spec,
    List<PatientQueueTicket> waiting,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.all(spec.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Cola en Espera',
                style: TextStyle(
                  fontSize: spec.isCompact ? 15.5 : 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              Text(
                '${waiting.length} turnos',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: _tealVibrant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (waiting.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No hay pacientes pendientes en la cola.',
                style: TextStyle(color: AppColors.slateText),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: waiting.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final ticket = waiting[index];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.navyPrimary.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _tealVibrant.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ticket.ticketCode,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _tealVibrant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ticket.patientName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navyPrimary,
                              ),
                            ),
                            Text(
                              '${ticket.specialty} · ${ticket.scheduledTime}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.slateText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentAttending;
    final waiting = _waitingTickets;
    final width = MediaQuery.sizeOf(context).width;
    final spec = _ResponsiveSpec.fromWidth(width);

    return Container(
      color: _canvasTint,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bodyContent = spec.isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: _buildActivePanel(spec, current, waiting),
                    ),
                    SizedBox(width: spec.sectionGap),
                    Expanded(
                      flex: 5,
                      child: _buildQueuePanel(spec, waiting),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildActivePanel(spec, current, waiting),
                    SizedBox(height: spec.sectionGap),
                    _buildQueuePanel(spec, waiting),
                  ],
                );

          return SingleChildScrollView(
            padding: EdgeInsets.all(spec.outerPadding),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - spec.outerPadding * 2)
                    .clamp(0.0, double.infinity),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderBanner(spec),
                  SizedBox(height: spec.sectionGap),
                  bodyContent,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PressScaleButton extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;

  const _PressScaleButton({
    required this.onTap,
    required this.child,
  });

  @override
  State<_PressScaleButton> createState() => _PressScaleButtonState();
}

class _PressScaleButtonState extends State<_PressScaleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: widget.child,
      ),
    );
  }
}