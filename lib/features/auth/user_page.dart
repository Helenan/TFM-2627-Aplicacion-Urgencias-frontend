import 'dart:ui';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/material.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/email_field.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/password_field.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/querying_text_field.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/role_select.dart';

import '../../services/specialty_service.dart';
import '../../services/user_service.dart';
import '../../utils/error_banner.dart';
import '../../utils/error_container.dart';
import '../../utils/sucess_banner.dart';
import '../register/data/specialty.dart';
import '../users/data/enums/user_role.dart';
import '../users/data/user.dart';

class UserPage extends StatefulWidget {
  final User? user;

  const UserPage({super.key, this.user});

  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _specialtyController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordConfirmationController = TextEditingController();

  bool _error = false;
  String _errorMessage = '';
  UserRole _selectedUserRole = UserRole.doctor;
  Specialty? _selectedSpecialty;

  bool _isSubmitting = false;

  bool get _isEditing => widget.user != null;

  bool get _isCurrentUser =>
      _isEditing &&
      widget.user!.mail.toLowerCase() ==
          FirebaseAuth.instance.currentUser?.email?.toLowerCase();

  @override
  void initState() {
    super.initState();

    final user = widget.user;

    if (user == null) return;

    _nameController.text = user.firstName;
    _surnameController.text = user.lastName;
    _emailController.text = user.mail;
    _selectedUserRole = user.role;

    if (user is Doctor) {
      _selectedSpecialty = user.specialty;
      _specialtyController.text = user.specialty.name;
    }
  }

  void _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) {
      return;
    }

    final password = _passwordController.text.trim();

    if (password != _passwordConfirmationController.text.trim()) {
      setState(() {
        _error = true;
        _errorMessage = 'Las contraseñas no son iguales';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = false;
    });

    final email = _emailController.text.trim();

    final newUser = User.create(
      role: _selectedUserRole,
      mail: email,
      firstName: _nameController.text.trim(),
      lastName: _surnameController.text.trim(),
      specialty: _selectedSpecialty,
    );

    final originalUser = widget.user;

    try {
      if (originalUser == null) {
        await UserService().createUser(email, password, newUser);
      } else {
        await UserService().updateUser(originalUser, newUser, password);
      }

      if (!mounted) {
        return;
      }
      Navigator.pop(context, true);
      showSuccessBanner(
        context,
        _isEditing
            ? 'Usuario actualizado correctamente.'
            : 'Usuario creado correctamente.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSubmitting = false);

      if (e is FirebaseFunctionsException) {
        if (e.code == "already-exists") {
          setState(() {
            _error = true;
            _errorMessage = 'Ya existe un usuario registrado con ese correo.\n Pruebe otro correo.';
          });
        } else if (e.code == "failed-precondition") {
          setState(() {
            _error = true;
            _errorMessage = 'No se puede realizar esta acción. No se cumplen las condiciones para realizarla.';
          });
        }
        return;
      }

      showErrorBanner(
        context,
        'Ha ocurrido un error al ${_isEditing ? 'modificar' : 'registrar'} al usuario.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Modificar usuario' : 'Añadir un usuario'),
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
                                Text(
                                  'Nombre',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),

                                TextFormField(
                                  controller: _nameController,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Nombre del usuario';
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

                                TextFormField(
                                  controller: _surnameController,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => () {},
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Apellidos del usuario';
                                    }

                                    return null;
                                  },
                                ),

                                const SizedBox(height: 22),

                                RoleSelect(
                                  selectedRole: _selectedUserRole,
                                  enabled: !_isCurrentUser,
                                  onChanged: (role) {
                                    if (role == null) {
                                      throw ArgumentError.notNull('role');
                                    }
                                    setState(() {
                                      _selectedUserRole = role;
                                    });
                                  },
                                ),

                                if (_selectedUserRole == UserRole.doctor) ...[
                                  const SizedBox(height: 22),

                                  Text(
                                    'Especialidad',
                                    textAlign: TextAlign.left,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  QueryingTextField(
                                    controller: _specialtyController,
                                    queryMethod:
                                        SpecialtyService().querySpecialty,
                                    displayItem: (specialty) => specialty.name,
                                    childrenOf: (specialty) =>
                                        specialty.subspecialties,
                                    optionsMaxHeight: 300,
                                    hintText: 'Busca una especialidad',
                                    onSelected: (specialty) {
                                      _selectedSpecialty = specialty;
                                    },
                                    onChanged: (value) {
                                      _selectedSpecialty = null;
                                    },
                                    validator: (value) {
                                      if (_selectedSpecialty == null) {
                                        return 'Seleccione una especialidad de la lista';
                                      }

                                      return null;
                                    },
                                  ),
                                ],

                                const SizedBox(height: 22),

                                EmailField(
                                  emailController: _emailController,
                                  submit: () {},
                                ),

                                const SizedBox(height: 22),

                                PasswordField(
                                  passwordController: _passwordController,
                                  submit: () {},
                                  label: _isEditing
                                      ? 'Nueva contraseña (opcional)'
                                      : 'Contraseña',
                                  optional: _isEditing,
                                ),

                                const SizedBox(height: 22),

                                PasswordField(
                                  passwordController:
                                      _passwordConfirmationController,
                                  submit: () {},
                                  label: 'Confirma la contraseña',
                                  optional: _isEditing,
                                ),

                                if (_error) ...[
                                  const SizedBox(height: 22),
                                  ErrorContainer(errorMessage: _errorMessage),
                                ],

                                const SizedBox(height: 16),

                                SizedBox(
                                  height: 52,
                                  child: ElevatedButton(
                                    onPressed: _isSubmitting ? null : _submit,
                                    child: Text(
                                      _isEditing
                                          ? 'Guardar cambios'
                                          : 'Crear usuario',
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
