import 'package:flutter/material.dart';

import '../../services/register_service.dart';
import '../users/data/user.dart';
import 'data/patient_register.dart';
import 'register_view_page.dart';

class RegisterList extends StatefulWidget {
  final bool isDoctor; // Otherwise, nurse

  const RegisterList({super.key, required this.isDoctor});

  @override
  State<RegisterList> createState() => _RegisterListState();
}

class _RegisterListState extends State<RegisterList> {
  List<PatientRegister>? _registers;
  bool _hasError = false;
  bool _wasCovered = false;

  @override
  void initState() {
    super.initState();
    _loadRegisters();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;

    if (!isCurrent) {
      _registers = null;
      _hasError = false;
    } else if (_wasCovered) {
      _loadRegisters();
    }

    _wasCovered = !isCurrent;
  }

  Future<void> _loadRegisters() async {
    try {
      final registers = await RegisterService().getAssignedRegisters();

      if (!mounted) return;

      setState(() {
        _registers = registers;
        _hasError = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _hasError = true);
    }
  }

  void _retry() {
    setState(() {
      _registers = null;
      _hasError = false;
    });
    _loadRegisters();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'No se han podido cargar los registros.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _retry,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    final registers = _registers;

    if (registers == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _loadRegisters,
      child: ListView(
        // Allows pulling to refresh even when the list doesn't fill the screen
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text('Mis registros', style: TextStyle(fontSize: 20)),
          ),
          if (registers.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: Text(
                'No tienes registros abiertos.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final register in registers) _buildRegister(register),
        ],
      ),
    );
  }

  Widget _buildRegister(PatientRegister register) {
    final patient = register.patient;

    return Card(
      color: Colors.white70,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: () => _openRegister(register),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${patient.firstName} ${patient.lastName}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              _buildField('Documento', patient.identityDocument),
              _buildField('Especialidad', register.specialty.name),
              _buildField('Síntomas', register.symptoms),
              _buildField('Doctor', _fullName(register.doctor)),
              _buildField('Enfermero', _fullName(register.nurse)),
            ],
          ),
        ),
      ),
    );
  }

  void _openRegister(PatientRegister register) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            RegisterViewPage(register: register, isDoctor: widget.isDoctor),
      ),
    );
  }

  Widget _buildField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(
        TextSpan(
          children: [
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

  String _fullName(User? user) =>
      user == null ? 'Sin asignar' : '${user.firstName} ${user.lastName}';
}
