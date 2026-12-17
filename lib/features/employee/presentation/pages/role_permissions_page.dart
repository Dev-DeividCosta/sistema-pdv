import 'package:flutter/material.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';

class RolePermissionsPage extends StatefulWidget {
  const RolePermissionsPage({super.key});

  @override
  State<RolePermissionsPage> createState() => _RolePermissionsPageState();
}

class _RolePermissionsPageState extends State<RolePermissionsPage> {
  String _role = AppRoles.salesperson;

  @override
  Widget build(BuildContext context) {
    final permissions = AppPermissions.labels.keys.toList(growable: false);
    final enabledPermissions = AccessControl.permissionsFor(_role);
    final isAdministrator = _role == AppRoles.administrator;

    return Scaffold(
      backgroundColor: const Color(0xFF171717),
      appBar: const AppAppBar(
        title: 'Permissões por cargo',
        backgroundColor: AppMenuColors.employees,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Permissões fixas incluídas no aplicativo. Para mudar estas regras, é necessário publicar uma nova versão.',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Selecione o cargo',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: AppRoles.salesperson, label: Text('Vendedor')),
                    ButtonSegment(value: AppRoles.collector, label: Text('Cobrador')),
                    ButtonSegment(value: AppRoles.administrator, label: Text('Administrador')),
                  ],
                  selected: {_role},
                  onSelectionChanged: (value) => setState(() => _role = value.first),
                ),
                const SizedBox(height: 16),
                Text(
                  isAdministrator
                      ? 'O administrador tem acesso livre a qualquer recurso do aplicativo.'
                      : 'Permissões definidas para ${AppRoles.label(_role)}:',
                  style: TextStyle(color: Colors.grey[300]),
                ),
                const SizedBox(height: 12),
                Card(
                  color: const Color(0xFF262626),
                  child: Column(
                    children: [
                      for (final permission in permissions)
                        SwitchListTile(
                          title: Text(
                            AppPermissions.labels[permission] ?? permission,
                            style: const TextStyle(color: Colors.white),
                          ),
                          value: isAdministrator || enabledPermissions.contains(permission),
                          onChanged: null,
                          activeThumbColor: AppMenuColors.employees,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Esta tela é apenas informativa. As permissões não são consultadas nem alteradas no Supabase.',
                  style: TextStyle(color: Colors.grey[500], fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}