import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/colors.dart';
import '../../services/register_service.dart';
import '../../utils/error_banner.dart';
import '../../utils/sucess_banner.dart';
import '../users/data/enums/user_role.dart';
import '../users/data/user.dart';
import 'data/enums/allergy_knowledge.dart';
import 'data/enums/biological_sex.dart';
import 'data/enums/blood_group.dart';
import 'data/patient.dart';
import 'data/patient_register.dart';
import 'register_page.dart';
import 'staff_picker.dart';

class RegisterViewPage extends StatefulWidget {
  final PatientRegister register;
  final bool isDoctor; // Otherwise, the user is a nurse

  const RegisterViewPage({
    super.key,
    required this.register,
    required this.isDoctor,
  });

  @override
  State<RegisterViewPage> createState() => _RegisterViewPageState();
}

class _RegisterViewPageState extends State<RegisterViewPage> {
  late PatientRegister _register = widget.register;
  bool _isReloading = false;

  Future<void> _edit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) =>
            RegisterPage(register: _register, isDoctor: widget.isDoctor),
      ),
    );

    if (saved != true || !mounted) return;

    await _reload();
  }

  Future<void> _assign(UserRole role, User? current) async {
    final user = await showStaffPicker(
      context,
      role: role,
      specialty: _register.specialty,
      assigned: current,
    );

    if (user == null || !mounted) return;

    final replacesOwnRole =
        role == (widget.isDoctor ? UserRole.doctor : UserRole.nurse);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Asignar personal'),
        content: Text(
          '¿Asignar a ${_fullName(user)} a este registro?'
          '${replacesOwnRole ? ' Dejarás de verlo.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Asignar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isReloading = true);

    try {
      await RegisterService().assignStaff(_register, user);

      if (!mounted) return;

      showSuccessBanner(context, 'Personal asignado correctamente.');
      await _reload();
    } catch (e) {
      if (!mounted) return;

      setState(() => _isReloading = false);
      showErrorBanner(
        context,
        'Ha ocurrido un error al asignar el personal. Pruebe otra vez en unos minutos y si el problema persiste contacte con el administrador.',
      );
    }
  }

  Future<void> _reload() async {
    setState(() => _isReloading = true);

    try {
      final registers = await RegisterService().getAssignedRegisters();

      if (!mounted) return;

      final updatedRegister = registers
          .where(
            (register) =>
                register.patient.identityDocument ==
                _register.patient.identityDocument,
          )
          .firstOrNull;

      if (updatedRegister == null) {
        _close();
        return;
      }

      setState(() {
        _register = updatedRegister;
        _isReloading = false;
      });
    } catch (e) {
      if (!mounted) return;

      _close();
      showErrorBanner(context, 'No se ha podido actualizar la vista.');
    }
  }

  // Banners are routes too, so a pop could close them instead of this page
  void _close() => Navigator.removeRoute(context, ModalRoute.of(context)!);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: _buildHeader()),
      body: SafeArea(
        child: _isReloading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: DefaultTextStyle.merge(
                      style: Theme.of(context).textTheme.bodyLarge,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildPatient(),
                          ..._buildSection('Equipo asignado', [
                            _buildStaff(
                              'Doctor',
                              UserRole.doctor,
                              _register.doctor,
                              canChange: widget.isDoctor,
                            ),
                            _buildStaff(
                              'Enfermero',
                              UserRole.nurse,
                              _register.nurse,
                              canChange: true,
                            ),
                          ]),
                          ..._buildSection('Síntomas', [
                            Text(_register.symptoms),
                          ]),
                          ..._buildMedicalInformation(),
                          if (_hasText(_register.treatment))
                            ..._buildSection('Tratamiento', [
                              Text(_register.treatment!),
                            ]),
                          const SizedBox(height: 32),
                          SizedBox(
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: _edit,
                              icon: const Icon(Icons.edit),
                              label: const Text('Editar'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildHeader() {
    final createdAt = _register.createdAt;
    final date = createdAt == null
        ? null
        : DateFormat('dd/MM/yyyy HH:mm').format(createdAt.toLocal());

    return Text(
      [?date, _register.specialty.name].join(' · '),
      maxLines: 2,
      softWrap: true,
    );
  }

  Widget _buildPatient() {
    final Patient patient = _register.patient;
    final bloodGroup = patient.bloodGroup == BloodGroup.other
        ? patient.otherBloodGroup ?? ''
        : patient.bloodGroup.displayName;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.person_outline,
          size: 72,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${patient.firstName} ${patient.lastName}, '
                '${patient.identityDocument}',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              _buildField('Nacimiento', patient.dateOfBirth),
              _buildField('Sexo biológico', patient.biologicalSex.displayName),
              _buildField('Grupo sanguíneo', bloodGroup),
              _buildAllergies(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAllergies() {
    final patient = _register.patient;

    if (patient.allergyKnowledge != AllergyKnowledge.withKnownAllergies) {
      return _buildField('Alergias', patient.allergyKnowledge.displayName);
    }

    return _buildField(
      'Alergias',
      patient.allergies ?? '',
      icon: Icons.error_outline,
    );
  }

  List<Widget> _buildMedicalInformation() {
    final patient = _register.patient;
    final fields = {
      'Medicación actual': patient.actualMedication,
      'Enfermedades crónicas': patient.chronicDiseases,
      'Otras condiciones médicas': patient.otherMedicalInformation,
    };
    final filledFields = [
      for (final MapEntry(:key, :value) in fields.entries)
        if (_hasText(value)) _buildField(key, value!),
    ];

    if (filledFields.isEmpty) return [];

    return _buildSection('Información médica', filledFields);
  }

  List<Widget> _buildSection(String title, List<Widget> children) {
    return [
      const SizedBox(height: 28),
      Text(
        title,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      ...children,
    ];
  }

  Widget _buildStaff(
    String label,
    UserRole role,
    User? user, {
    required bool canChange,
  }) {
    return Row(
      children: [
        Expanded(child: _buildField(label, _fullName(user))),
        if (canChange)
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Cambiar ${label.toLowerCase()}',
            onPressed: () => _assign(role, user),
          ),
      ],
    );
  }

  Widget _buildField(String label, String value, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(
        TextSpan(
          children: [
            if (icon != null) ...[
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(
                  icon,
                  color: AppColors.alert,
                  size: Theme.of(context).textTheme.titleLarge?.fontSize,
                ),
              ),
              const TextSpan(text: ' '),
            ],
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  bool _hasText(String? value) => value != null && value.trim().isNotEmpty;

  String _fullName(User? user) =>
      user == null ? 'Sin asignar' : '${user.firstName} ${user.lastName}';
}
