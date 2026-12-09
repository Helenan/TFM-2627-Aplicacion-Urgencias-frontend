import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/material.dart';

import '../../services/user_service.dart';
import '../../utils/error_banner.dart';
import '../../utils/sucess_banner.dart';
import '../auth/user_page.dart';
import 'data/enums/user_role.dart';
import 'data/user.dart';

class UserListPage extends StatefulWidget {
  const UserListPage({super.key});

  @override
  State<UserListPage> createState() => _UserListPageState();
}

class _UserListPageState extends State<UserListPage> {
  final _searchController = TextEditingController();

  Timer? _searchTimer;
  Future<({List<User> users, bool hasMore})>? _currentRequest;
  String _searchText = '';

  List<User>? _users;
  bool _hasMore = false;
  bool _hasError = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    final request = UserService().searchUsers(_searchText);
    _currentRequest = request;

    setState(() {
      _users = null;
      _hasError = false;
    });

    try {
      final result = await request;

      if (!mounted || !identical(_currentRequest, request)) return;

      setState(() {
        _users = result.users;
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
      _loadUsers();
    });
  }

  Future<void> _editUser(User user) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => UserPage(user: user)),
    );

    if (updated == true && mounted) {
      _loadUsers();
    }
  }

  Future<void> _deleteUser(User user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar usuario'),
        content: Text(
          '¿Seguro que quieres eliminar a ${user.firstName} ${user.lastName} '
          '(${user.mail})? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);

    try {
      await UserService().deleteUser(user);

      if (!mounted) return;

      showSuccessBanner(context, 'Usuario eliminado correctamente.');
      _loadUsers();
    } catch (e) {
      if (!mounted) return;

      showErrorBanner(
        context,
        e is FirebaseFunctionsException &&
                (e.code == 'failed-precondition' || e.code == 'not-found')
            ? e.message!
            : 'Ha ocurrido un error al eliminar al usuario. Pruebe otra vez en unos minutos y si el problema persiste contacte con el administrador.',
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDeleting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Usuarios'), centerTitle: true),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  decoration: const InputDecoration(
                    hintText: 'Busca por nombre o correo',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              Expanded(child: _buildUsers()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUsers() {
    if (_hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'No se han podido cargar los usuarios.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadUsers,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    final users = _users;

    if (users == null || _isDeleting) {
      return const Center(child: CircularProgressIndicator());
    }

    if (users.isEmpty) {
      return const Center(child: Text('No se han encontrado usuarios.'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final user in users) _buildUser(user),
        if (_hasMore)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Se muestran los primeros ${users.length} resultados. '
              'Afina la búsqueda para ver otros.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  Widget _buildUser(User user) {
    final isCurrentUser =
        user.mail.toLowerCase() ==
        FirebaseAuth.instance.currentUser?.email?.toLowerCase();
    final role = switch (user) {
      Doctor(:final specialty) =>
        '${user.role.displayName} · ${specialty.name}',
      _ => user.role.displayName,
    };

    return Card(
      color: Colors.white70,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.hardEdge,
      child: ListTile(
        onTap: () => _editUser(user),
        title: Text(
          '${user.firstName} ${user.lastName}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text('${user.mail}\n$role'),
        isThreeLine: true,
        trailing: isCurrentUser
            ? null
            : IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                tooltip: 'Eliminar usuario',
                onPressed: () => _deleteUser(user),
              ),
      ),
    );
  }
}
