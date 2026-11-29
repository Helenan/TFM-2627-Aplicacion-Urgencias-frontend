import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/services/auth_service.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/bottom_navbar.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/error_banner.dart';
import 'package:tfm_2627_aplicacion_urgencias_frontend/utils/nav_entry.dart';

import '../../app/routes.dart';
import '../register/register_list.dart';
import '../users/data/enums/user_role.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final authorization = AuthorizationService();
  bool _isAdmin = false;
  bool _isDoctor = false;
  bool _isNurse = false;

  @override
  void initState() {
    super.initState();
    _checkUser();
  }

  Future<void> _checkUser() async {
    final role = await authorization.getCurrentRole();

    if (!mounted) return;

    setState(() {
      _isAdmin = role == UserRole.admin;
      _isDoctor = role == UserRole.doctor;
      _isNurse = role == UserRole.nurse;
    });
  }

  Future<void> _logout() async {
    try {
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.login,
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      showErrorBanner(context, 'No se ha podido cerrar la sesión.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Urgencias'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: _logout,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Menú', style: TextStyle(fontSize: 24)),
              ),
              const Divider(height: 1),
              if (_isDoctor)
                ListTile(
                  minTileHeight: 64,
                  leading: Icon(
                    Icons.local_hospital,
                    size: 27,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: const Text(
                    'Registrar paciente',
                    style: TextStyle(fontSize: 17),
                  ),
                  onTap: () {
                    Navigator.pop(context); // close the drawer
                    Navigator.pushNamed(context, AppRoutes.register);
                  },
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _isDoctor
          ? BottomNavbar(
              entries: [
                NavEntry(
                  icon: const Icon(Icons.local_hospital),
                  label: 'Registrar paciente',
                  onTap: (context) =>
                      Navigator.pushNamed(context, AppRoutes.register),
                ),
              ],
            )
          : null,
      body: _isDoctor || _isNurse
          ? SafeArea(child: RegisterList(isDoctor: _isDoctor))
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    if (_isAdmin) ...[
                      _buildAdminCard(
                        icon: Icons.person_add_alt_1,
                        title: 'Crear usuario',
                        description: 'Registrar un nuevo usuario.',
                        route: AppRoutes.user,
                      ),
                      _buildAdminCard(
                        icon: Icons.manage_accounts,
                        title: 'Gestionar usuarios',
                        description: 'Buscar y eliminar usuarios.',
                        route: AppRoutes.userList,
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildAdminCard({
    required IconData icon,
    required String title,
    required String description,
    required String route,
  }) {
    return Card(
      clipBehavior: Clip.hardEdge,
      color: Colors.white70,
      child: InkWell(
        onTap: () {
          Navigator.pushNamed(context, route);
        },
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 24, color: Colors.blue),
                  const SizedBox(width: 12),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: const TextStyle(color: Colors.black87, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
