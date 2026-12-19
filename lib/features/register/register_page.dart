import 'dart:ui';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/features/register/data/enums/allergy_knowledge.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/features/register/data/enums/biological_sex.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/services/patient_service.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/services/specialty_service.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/services/user_service.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/allergy_knowledge_select.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/biological_sex_select.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/blood_group_select.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/date_field.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/querying_text_field.dart';

import '../../services/register_service.dart';
import '../../utils/app_text_field.dart';
import '../../utils/error_banner.dart';
import '../../utils/sucess_banner.dart';
import '../users/data/enums/user_role.dart';
import '../users/data/user.dart';
import 'data/enums/blood_group.dart';
import 'data/patient.dart';
import 'data/patient_register.dart';
import 'data/specialty.dart';
import 'staff_picker.dart';

class RegisterPage extends StatefulWidget {
  final PatientRegister? register;
  final bool isDoctor;

  const RegisterPage({super.key, this.register, this.isDoctor = true});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _identityController = TextEditingController();
  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _dateController = TextEditingController();
  final _symptomsController = TextEditingController();
  final _otherBloodGroupController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _actualMedicationController = TextEditingController();
  final _chronicDiseasesController = TextEditingController();
  final _otherConditionsController = TextEditingController();
  final _specialtyController = TextEditingController();
  final _treatmentController = TextEditingController();
  final _doctorController = TextEditingController();
  final _nurseController = TextEditingController();

  bool get _isEditing => widget.register != null;

  bool get _canEditClinicalData => !_isEditing || widget.isDoctor;

  BiologicalSex _selectedBiologicalSex = BiologicalSex.unspecified;
  AllergyKnowledge _selectedAllergyKnowledge = AllergyKnowledge.unknown;
  BloodGroup _selectedBloodGroup = BloodGroup.unknown;

  late Patient? patient;
  Specialty? _selectedSpecialty;
  User? _selectedDoctor;
  User? _selectedNurse;

  bool _isSubmitting = false;
  bool _doctorRequired = false;

  @override
  void initState() {
    super.initState();

    final register = widget.register;

    if (register == null) return;

    patient = register.patient;
    _identityController.text = register.patient.identityDocument;
    _symptomsController.text = register.symptoms;
    _treatmentController.text = register.treatment ?? "";
    _specialtyController.text = register.specialty.name;
    _selectedSpecialty = register.specialty;
    _fillPatientData();
  }

  Future<bool> _confirmSpecialtyChange() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambiar especialidad'),
        content: const Text(
          'Si no tienes la nueva especialidad, el registro puede asignarse a '
          'otro doctor y dejarías de verlo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    return confirmed ?? false;
  }

  void _fillPatientData() {
    if (patient != null) {
      // The patient should be queried by identity,
      // so we don't need to set the identity
      setState(() {
        _nameController.text = patient!.firstName;
        _surnameController.text = patient!.lastName;
        _dateController.text = patient!.dateOfBirth;
        _selectedBiologicalSex = patient!.biologicalSex;
        _selectedBloodGroup = patient!.bloodGroup;
        _otherBloodGroupController.text = patient!.otherBloodGroup ?? "";
        _selectedAllergyKnowledge = patient!.allergyKnowledge;
        _allergiesController.text = patient!.allergies ?? "";
        _actualMedicationController.text = patient!.actualMedication ?? "";
        _chronicDiseasesController.text = patient!.chronicDiseases ?? "";
        _otherConditionsController.text =
            patient!.otherMedicalInformation ?? "";
      });
    } else {
      setState(() {
        _nameController.text = "";
        _surnameController.text = "";
        _dateController.text = "";
        _selectedBiologicalSex = BiologicalSex.unspecified;
        _selectedBloodGroup = BloodGroup.unknown;
        _otherBloodGroupController.text = "";
        _selectedAllergyKnowledge = AllergyKnowledge.unknown;
        _allergiesController.text = "";
        _actualMedicationController.text = "";
        _chronicDiseasesController.text = "";
        _otherConditionsController.text = "";
      });
    }
  }

  void _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) {
      return;
    }

    final existingRegister = widget.register;

    if (existingRegister != null &&
        _selectedSpecialty!.name != existingRegister.specialty.name) {
      if (!await _confirmSpecialtyChange() || !mounted) return;
    }

    setState(() => _isSubmitting = true);

    final identityDocument = _identityController.text.trim();

    final Patient formPatient = Patient(
      identityDocument: identityDocument,
      dateOfBirth: _dateController.text.trim(),
      firstName: _nameController.text.trim(),
      lastName: _surnameController.text.trim(),
      biologicalSex: _selectedBiologicalSex,
      bloodGroup: _selectedBloodGroup,
      otherBloodGroup: _selectedBloodGroup == BloodGroup.other
          ? _otherBloodGroupController.text.trim()
          : "",
      allergyKnowledge: _selectedAllergyKnowledge,
      allergies:
          _selectedAllergyKnowledge == AllergyKnowledge.withKnownAllergies
          ? _allergiesController.text.trim()
          : "",
      actualMedication: _actualMedicationController.text.trim(),
      chronicDiseases: _chronicDiseasesController.text.trim(),
      otherMedicalInformation: _otherConditionsController.text.trim(),
    );

    try {
      if (existingRegister == null) {
        await RegisterService().registerPatient(
          PatientRegister(
            patient: formPatient,
            symptoms: _symptomsController.text.trim(),
            specialty: _selectedSpecialty!,
            doctor: _selectedDoctor,
            nurse: _selectedNurse,
          ),
        );
      } else {
        await RegisterService().updateRegister(
          existingRegister.copyWith(
            patient: formPatient,
            symptoms: _symptomsController.text.trim(),
            treatment: _treatmentController.text.trim(),
            specialty: _selectedSpecialty!,
          ),
        );
      }

      if (!mounted) {
        return;
      }
      Navigator.pop(context, true);
      showSuccessBanner(
        context,
        _isEditing
            ? 'Registro actualizado correctamente.'
            : 'Registro creado correctamente.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSubmitting = false);

      if (e is FirebaseFunctionsException && e.details == 'no-doctor') {
        setState(() => _doctorRequired = true);
        _formKey.currentState!.validate();
        return;
      }

      showErrorBanner(
        context,
        e is FirebaseFunctionsException && e.code == 'already-exists'
            ? 'El paciente ya tiene un registro abierto.'
            : 'Ha ocurrido un error al guardar el registro. Pruebe otra vez en unos minutos y si el problema persiste contacte con el administrador.',
      );
    }
  }

  List<Widget> _buildStaffField(String label, User? user) {
    return [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      AppTextField(
        initialValue: user == null
            ? 'Sin asignar'
            : '${user.firstName} ${user.lastName}',
        readOnly: true,
      ),
      const SizedBox(height: 22),
    ];
  }

  void _setSpecialty(Specialty? specialty) {
    setState(() {
      _selectedSpecialty = specialty;
      _doctorRequired = false;
    });

    for (final controller in [_doctorController, _nurseController]) {
      controller.selection = const TextSelection.collapsed(offset: -1);
    }
  }

  List<Widget> _buildStaffSelector(
    String label,
    UserRole role,
    TextEditingController controller,
    User? selected,
    void Function(User? user) onChanged,
  ) {
    return [
      const SizedBox(height: 22),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      QueryingTextField<StaffMember>(
        key: ValueKey((role, _selectedSpecialty?.name)),
        controller: controller,
        queryMethod: (text) async {
          final result = await UserService().searchStaff(
            role,
            text,
            specialty: _selectedSpecialty,
          );

          return (items: result.staff, hasMore: result.hasMore);
        },
        displayItem: (member) =>
            '${member.user.firstName} ${member.user.lastName}',
        subtitle: staffDetails,
        separatorBefore: staffDivider,
        minQueryLength: 0,
        optionsMaxHeight: 300,
        hintText: 'Asignación automática',
        onSelected: (member) => setState(() => onChanged(member.user)),
        onChanged: (value) => setState(() => onChanged(null)),
        validator: (value) {
          if (value != null && value.trim().isNotEmpty && selected == null) {
            return 'Seleccione una persona de la lista';
          }

          if (role == UserRole.doctor && _doctorRequired && selected == null) {
            return 'Sin doctor especialista disponible, seleccione uno';
          }

          return null;
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isEditing ? 'Detalles del registro' : 'Registrar un paciente',
          ),
          centerTitle: true,
        ),
        body: Stack(
          children: [
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 420,
                          minHeight: constraints.maxHeight - 48,
                        ),
                        child: IntrinsicHeight(
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_isEditing) ...[
                                  ..._buildStaffField(
                                    'Doctor',
                                    widget.register!.doctor,
                                  ),
                                  ..._buildStaffField(
                                    'Enfermero/a',
                                    widget.register!.nurse,
                                  ),
                                ],

                                Text(
                                  'DNI/NIE/NIF',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                if (_isEditing)
                                  AppTextField(
                                    controller: _identityController,
                                    readOnly: true,
                                  )
                                else
                                  QueryingTextField(
                                    controller: _identityController,
                                    queryMethod: PatientService().queryPatient,
                                    displayItem: (patient) =>
                                        '${patient.identityDocument} | ${patient.firstName} ${patient.lastName}',
                                    selectedText: (patient) =>
                                        patient.identityDocument,
                                    onSelected: (patient) {
                                      this.patient = patient;
                                      _fillPatientData();
                                    },
                                    onChanged: (value) {
                                      patient = null;
                                    },
                                    validator: (value) {
                                      if (value != null &&
                                          !RegExp(r'^[0-9]{8}[A-Z]$')
                                              .hasMatch(value)) {
                                        return "Debe introducir un DNI válido.";
                                      }

                                      return null;
                                    },
                                  ),

                                const SizedBox(height: 22),

                                Text(
                                  'Nombre',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                AppTextField(
                                  controller: _nameController,
                                  readOnly: _isEditing,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Nombre del paciente';
                                    }

                                    return null;
                                  },
                                ),

                                const SizedBox(height: 22),

                                Text(
                                  'Apellidos',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                AppTextField(
                                  controller: _surnameController,
                                  readOnly: _isEditing,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Apellidos del paciente';
                                    }

                                    return null;
                                  },
                                ),

                                const SizedBox(height: 22),

                                DateField(
                                  label: 'Fecha de nacimiento',
                                  dateController: _dateController,
                                  submit: () {},
                                  readOnly: _isEditing,
                                ),

                                const SizedBox(height: 22),

                                BiologicalSexSelect(
                                  selected: _selectedBiologicalSex,
                                  enabled: !_isEditing,
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedBiologicalSex =
                                          value ?? BiologicalSex.unspecified;
                                    });
                                  },
                                ),
                                const SizedBox(height: 22),

                                BloodGroupSelect(
                                  selected: _selectedBloodGroup,
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedBloodGroup =
                                          value ?? BloodGroup.unknown;
                                    });
                                  },
                                ),

                                if (_selectedBloodGroup ==
                                    BloodGroup.other) ...[
                                  const SizedBox(height: 10),

                                  AppTextField(
                                    controller: _otherBloodGroupController,
                                    textInputAction: TextInputAction.done,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Especifique el grupo sanguíneo',
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Indique el grupo sanguíneo del paciente';
                                      }

                                      return null;
                                    },
                                  ),
                                ],

                                const SizedBox(height: 22),

                                AllergyKnowledgeSelect(
                                  selected: _selectedAllergyKnowledge,
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedAllergyKnowledge =
                                          value ?? AllergyKnowledge.unknown;
                                    });
                                  },
                                ),

                                if (_selectedAllergyKnowledge ==
                                    AllergyKnowledge.withKnownAllergies) ...[
                                  const SizedBox(height: 10),

                                  TextFormField(
                                    controller: _allergiesController,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => () {},
                                    minLines: 3,
                                    maxLines: 6,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Indique las alergias del paciente',
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Alergias del paciente';
                                      }

                                      return null;
                                    },
                                  ),
                                ],

                                const SizedBox(height: 22),

                                Text(
                                  'Medicación actual',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                TextFormField(
                                  controller: _actualMedicationController,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  minLines: 3,
                                  maxLines: 6,
                                ),

                                const SizedBox(height: 22),

                                Text(
                                  'Enfermedades crónicas',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                TextFormField(
                                  controller: _chronicDiseasesController,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  minLines: 3,
                                  maxLines: 6,
                                ),

                                const SizedBox(height: 22),

                                Text(
                                  'Otras condiciones médicas',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                TextFormField(
                                  controller: _otherConditionsController,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  minLines: 3,
                                  maxLines: 6,
                                ),

                                const SizedBox(height: 22),

                                Text(
                                  'Síntomas',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                AppTextField(
                                  controller: _symptomsController,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  minLines: 4,
                                  maxLines: 8,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Síntomas';
                                    }

                                    return null;
                                  },
                                ),

                                if (_isEditing) ...[
                                  const SizedBox(height: 22),

                                  Text(
                                    'Tratamiento',
                                    textAlign: TextAlign.left,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  AppTextField(
                                    controller: _treatmentController,
                                    readOnly: !_canEditClinicalData,
                                    minLines: 3,
                                    maxLines: 8,
                                  ),
                                ],

                                const SizedBox(height: 22),

                                Text(
                                  'Especialidad',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                if (_canEditClinicalData)
                                  QueryingTextField(
                                    controller: _specialtyController,
                                    queryMethod:
                                        SpecialtyService().querySpecialty,
                                    displayItem: (specialty) => specialty.name,
                                    childrenOf: (specialty) =>
                                        specialty.subspecialties,
                                    minQueryLength: 0,
                                    optionsMaxHeight: 300,
                                    hintText: 'Busca una especialidad',
                                    onSelected: _setSpecialty,
                                    onChanged: (value) => _setSpecialty(null),
                                    validator: (value) {
                                      if (_selectedSpecialty == null) {
                                        return 'Seleccione una especialidad de la lista';
                                      }

                                      return null;
                                    },
                                  )
                                else
                                  AppTextField(
                                    controller: _specialtyController,
                                    readOnly: true,
                                  ),

                                if (!_isEditing) ...[
                                  ..._buildStaffSelector(
                                    'Doctor (opcional)',
                                    UserRole.doctor,
                                    _doctorController,
                                    _selectedDoctor,
                                    (user) => _selectedDoctor = user,
                                  ),
                                  ..._buildStaffSelector(
                                    'Enfermero/a (opcional)',
                                    UserRole.nurse,
                                    _nurseController,
                                    _selectedNurse,
                                    (user) => _selectedNurse = user,
                                  ),
                                ],

                                const SizedBox(height: 16),

                                SizedBox(
                                  height: 52,
                                  child: ElevatedButton(
                                    onPressed: _isSubmitting ? null : _submit,
                                    child: Text(
                                      _isEditing
                                          ? 'Guardar cambios'
                                          : 'Crear registro',
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 16),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_isSubmitting)
              Positioned.fill(
                child: AbsorbPointer(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                    child: const ColoredBox(
                      color: Colors.black26,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
