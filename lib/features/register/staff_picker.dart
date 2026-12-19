import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/user_service.dart';
import '../users/data/enums/user_role.dart';
import '../users/data/user.dart';
import 'data/specialty.dart';

Future<User?> showStaffPicker(
  BuildContext context, {
  required UserRole role,
  Specialty? specialty,
  User? assigned,
}) {
  return showModalBottomSheet<User>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        _StaffPicker(role: role, specialty: specialty, assigned: assigned),
  );
}

String staffDetails(StaffMember member) {
  final openRegisters = 'Registros abiertos: ${member.openRegisters}';

  return switch (member.user) {
    Doctor(:final specialty) => '${specialty.name}\n$openRegisters',
    _ => openRegisters,
  };
}

Widget? staffDivider(List<StaffMember> staff, int index) {
  final isRecommended = staff[index].hasNeededSpecialty;

  if (index == 0 && isRecommended) {
    return _buildDivider('Recomendados');
  }

  if (index > 0 && staff[index - 1].hasNeededSpecialty && !isRecommended) {
    return _buildDivider('Otras especialidades');
  }

  return null;
}

Widget _buildDivider(String label) {
  return Row(
    children: [
      const Expanded(child: Divider()),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(label),
      ),
      const Expanded(child: Divider()),
    ],
  );
}

class _StaffPicker extends StatefulWidget {
  final UserRole role;
  final Specialty? specialty;
  final User? assigned;

  const _StaffPicker({required this.role, this.specialty, this.assigned});

  @override
  State<_StaffPicker> createState() => _StaffPickerState();
}

class _StaffPickerState extends State<_StaffPicker> {
  Timer? _searchTimer;
  Future<({List<StaffMember> staff, bool hasMore})>? _currentRequest;
  String _searchText = '';

  List<StaffMember>? _staff;
  bool _hasMore = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadStaff();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadStaff() async {
    final request = UserService().searchStaff(
      widget.role,
      _searchText,
      specialty: widget.specialty,
    );
    _currentRequest = request;

    setState(() {
      _staff = null;
      _hasError = false;
    });

    try {
      final result = await request;

      if (!mounted || !identical(_currentRequest, request)) return;

      setState(() {
        _staff = result.staff
            .where((member) => member.user.mail != widget.assigned?.mail)
            .toList();
        _hasMore = result.hasMore;
      });
    } catch (e) {
      if (!mounted || !identical(_currentRequest, request)) return;

      setState(() => _hasError = true);
    }
  }

  void _onSearchChanged(String value) {
    final text = value.trim();

    _searchTimer?.cancel();

    if (text == _searchText) return;

    _searchTimer = Timer(const Duration(milliseconds: 350), () {
      _searchText = text;
      _loadStaff();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                textInputAction: TextInputAction.search,
                onChanged: _onSearchChanged,
                decoration: const InputDecoration(
                  hintText: 'Busca por nombre o correo',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(child: _buildStaff()),
          ],
        ),
      ),
    );
  }

  Widget _buildStaff() {
    if (_hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'No se ha podido cargar el personal.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadStaff,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    final staff = _staff;

    if (staff == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (staff.isEmpty) {
      return const Center(child: Text('No se han encontrado resultados.'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (index, member) in staff.indexed) ...[
          ?staffDivider(staff, index),
          _buildMember(member),
        ],
        if (_hasMore)
          Text(
            'Se muestran los primeros ${staff.length} resultados. '
            'Afina la búsqueda para ver otros.',
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _buildMember(StaffMember member) {
    final user = member.user;

    return ListTile(
      onTap: () => Navigator.pop(context, user),
      title: Text('${user.firstName} ${user.lastName}'),
      subtitle: Text(staffDetails(member)),
    );
  }
}
