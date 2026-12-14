import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class MedicalServiceItem {
  final String id;
  final String name;
  final String description;
  final String requirements;
  final bool isActive;

  const MedicalServiceItem({
    required this.id,
    required this.name,
    required this.description,
    required this.requirements,
    required this.isActive,
  });

  factory MedicalServiceItem.fromJson(Map<String, dynamic> json) {
    return MedicalServiceItem(
      id: (json['id'] ?? '').toString(),
      name: (json['nombre'] ?? json['name'] ?? '').toString(),
      description:
          (json['descripcion'] ?? json['description'] ?? '').toString(),
      requirements:
          (json['requisitos'] ?? json['requirements'] ?? '').toString(),
      isActive: json['is_active'] == true,
    );
  }

  MedicalServiceItem copyWith({
    String? id,
    String? name,
    String? description,
    String? requirements,
    bool? isActive,
  }) {
    return MedicalServiceItem(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      requirements: requirements ?? this.requirements,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Datos que devuelve el formulario (sin id ni estado: eso lo decide la pantalla).
typedef ServiceDraft = ({
  String name,
  String description,
  String requirements,
});

OutlineInputBorder serviceFieldOutline(Color color, {double width = 1}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: width),
  );
}

class ServiceFormDialog extends StatefulWidget {
  const ServiceFormDialog({
    super.key,
    required this.isDuplicateName,
    this.existing,
  });

  final MedicalServiceItem? existing;
  final bool Function(String name) isDuplicateName;

  @override
  State<ServiceFormDialog> createState() => _ServiceFormDialogState();
}

class _ServiceFormDialogState extends State<ServiceFormDialog> {
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _reqCtrl;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _reqCtrl = TextEditingController(text: widget.existing?.requirements ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _reqCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop<ServiceDraft>((
      name: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      requirements: _reqCtrl.text.trim(),
    ));
  }

  InputDecoration _decoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppColors.surfaceWhite,
      border: serviceFieldOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
      enabledBorder:
          serviceFieldOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
      focusedBorder: serviceFieldOutline(_tealBright, width: 1.7),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _cardTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _tealBright.withValues(alpha: 0.35)),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _tealVibrant.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.medical_services_rounded,
              color: _tealVibrant,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _isEditing ? 'Editar Servicio' : 'Agregar Nuevo Servicio',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.navyPrimary,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  autofocus: !_isEditing,
                  maxLength: 60,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration(
                    'Nombre de la especialidad / servicio',
                    'Ej. Ginecología',
                  ).copyWith(counterText: ''),
                  validator: (v) {
                    final name = v?.trim() ?? '';
                    if (name.isEmpty) return 'Ingresa el nombre del servicio';
                    if (widget.isDuplicateName(name)) {
                      return 'Ya existe un servicio con este nombre. Usa otro nombre.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration(
                    'Descripción',
                    'Describe brevemente el servicio médico',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Ingresa una descripción'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _reqCtrl,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration(
                    'Requisitos básicos de la consulta',
                    'Ej. Cédula de identidad y orden previa',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Indica los requisitos básicos'
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(
              color: AppColors.slateText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ServiceBounceButton(
          onTap: _submit,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_tealVibrant, _tealBright]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _isEditing ? 'Actualizar' : 'Guardar',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ServiceBounceButton extends StatefulWidget {
  const ServiceBounceButton({
    super.key,
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<ServiceBounceButton> createState() => _ServiceBounceButtonState();
}

class _ServiceBounceButtonState extends State<ServiceBounceButton> {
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