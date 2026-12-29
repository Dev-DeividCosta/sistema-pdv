import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/app_form_utils.dart';
import '../../../../core/utils/cpf_validator.dart';
import '../../../../core/utils/email_validator.dart';
import '../../../../core/utils/input_formatters.dart';
import '../../../../core/widgets/forms/app_form_components.dart';
import '../../../../core/widgets/forms/app_form_layout.dart';
import '../../../../core/widgets/forms/app_form_select_field.dart';
import '../../../../core/widgets/forms/app_form_status_card.dart';
import '../../../../core/widgets/forms/app_form_text_field.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../../domain/entities/employee.dart';
import '../../../city/domain/entities/city.dart';
import '../../../city/presentation/providers/city_form_provider.dart';
import '../providers/employee_provider.dart';

class EmployeeFormPage extends ConsumerStatefulWidget {
  final EmployeeEntity? employee;
  final AppFormMode mode;

  const EmployeeFormPage({
    super.key,
    this.employee,
    this.mode = AppFormMode.create,
  });

  @override
  ConsumerState<EmployeeFormPage> createState() => _EmployeeFormPageState();
}

class _EmployeeFormPageState extends ConsumerState<EmployeeFormPage> {
  final _formKey = GlobalKey<FormState>();
  
  late AppFormMode _currentMode;
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _nicknameController;
  late final TextEditingController _taxIdController;
  late final TextEditingController _commissionController;
  late final TextEditingController _collectionCommissionController;
  String? _role;
  late Set<String> _selectedCityIds;
  late bool _isActive;

  bool get _isReadOnly => _currentMode.isReadOnly;

  // Apenas administrador pode criar/editar funcionarios e alterar o cargo.
  bool get _canManageEmployees =>
      AccessControl.has(AppPermissions.accessEmployees);

  // Somente quem nao e administrador tem o cargo travado. O administrador
  // (inclusive o admin do Supabase, sem cadastro de funcionario) pode
  // criar e alterar o cargo de qualquer funcionario normalmente.
  bool get _roleLocked => !_canManageEmployees;

  @override
  void initState() {
    super.initState();
    _currentMode = widget.mode;
    
    final e = widget.employee;
    _nameController = TextEditingController(text: e?.name ?? '');
    _emailController = TextEditingController(text: e?.email ?? '');
    _nicknameController = TextEditingController(text: e?.nickname ?? '');
    _taxIdController = TextEditingController(text: e?.taxId ?? '');
    _commissionController = TextEditingController(text: (e?.commissionPercent ?? 10).toString().replaceAll('.', ','));
    _collectionCommissionController = TextEditingController(
      text: (e?.collectionCommissionPercent ?? 10).toString().replaceAll('.', ','),
    );
    _role = e?.role;
    _selectedCityIds = {...(e?.cityIds ?? const <String>[])};
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _nicknameController.dispose();
    _taxIdController.dispose();
    _commissionController.dispose();
    _collectionCommissionController.dispose();
    super.dispose();
  }

  String? _taxIdValidator(String? value) =>
      _isReadOnly || value == null || value.trim().isEmpty
          ? null
          : CpfValidator.isValid(value)
              ? null
              : 'CPF inválido';

  String? _optional(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  String? _emailValidator(String? value) {
    if (_isReadOnly || value == null || value.trim().isEmpty) return null;
    return EmailValidator.isValid(value) ? null : 'Email inválido';
  }

  void _requestEdit() {
    if (!_isReadOnly) return;
    if (!_canManageEmployees) {
      AccessControl.pushBlocked(context);
      return;
    }
    AppFormUtils.showEditModeDialog(
      context: context,
      onConfirm: () => setState(() => _currentMode = AppFormMode.edit),
    );
  }

  double get _commissionValue => double.tryParse(_commissionController.text.trim().replaceAll(',', '.')) ?? 10;
  double get _collectionCommissionValue =>
      double.tryParse(_collectionCommissionController.text.trim().replaceAll(',', '.')) ?? 10;

  String? _commissionValidator(String? value) {
    if (_isReadOnly) return null;
    final parsed = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
    if (parsed == null) return 'Informe um percentual válido';
    if (parsed < 0 || parsed > 100) return 'A comissão deve ficar entre 0% e 100%';
    return null;
  }

  Widget _buildOperatingCitiesField() {
    final citiesAsync = ref.watch(citiesStreamProvider);
    return citiesAsync.when(
      loading: () => const InputDecorator(
        decoration: InputDecoration(labelText: 'Cidades de atuação'),
        child: LinearProgressIndicator(),
      ),
      error: (error, stack) => InputDecorator(
        decoration: const InputDecoration(labelText: 'Cidades de atuação'),
        child: Text('Erro ao carregar cidades: $error'),
      ),
      data: (cities) {
        final visibleCities = cities
            .where((city) => city.isActive || _selectedCityIds.contains(city.id))
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        final options = <String, String>{
          for (final CityEntity city in visibleCities)
            city.id: '${city.name} - ${city.state}${city.isActive ? '' : ' (inativa)'}',
        };
        return AppFormSelectField<String>(
          label: 'Cidades de atuação',
          value: null,
          selectedValues: _selectedCityIds,
          options: options,
          multiSelect: true,
          readOnly: _isReadOnly,
          onReadOnlyTap: _requestEdit,
          sheetTitle: 'Selecione as cidades de atuação',
          primaryColor: AppMenuColors.employees,
          onMultiChanged: (values) => setState(() => _selectedCityIds = {...values}),
          multiValidator: (values) => !_isReadOnly && (values == null || values.isEmpty)
              ? 'Selecione pelo menos uma cidade'
              : null,
        );
      },
    );
  }

  void _save() {
    if (_isReadOnly || !_formKey.currentState!.validate()) return;
    if (!_canManageEmployees) {
      AccessControl.pushBlocked(context);
      return;
    }
    // Cargo nunca e alterado por quem nao e administrador.
    final String effectiveRole = _roleLocked
        ? EmployeeRole.normalize(widget.employee?.role ?? _role ?? EmployeeRole.salesperson)
        : EmployeeRole.normalize(_role ?? EmployeeRole.salesperson);
    
    final current = widget.employee;
    final employeeToSave = (_currentMode.isEditing && current != null)
        ? current.copyWith(
            name: _nameController.text.trim(),
            email: _optional(_emailController),
            nickname: _optional(_nicknameController),
            taxId: _optional(_taxIdController),
            isActive: _isActive,
            commissionPercent: _commissionValue,
            collectionCommissionPercent: _collectionCommissionValue,
            role: effectiveRole,
            cityIds: _selectedCityIds.toList(),
          )
        : EmployeeEntity.createNew(
            name: _nameController.text.trim(),
            email: _optional(_emailController),
            nickname: _optional(_nicknameController),
            taxId: _optional(_taxIdController),
            isActive: _isActive,
            commissionPercent: _commissionValue,
            collectionCommissionPercent: _collectionCommissionValue,
            role: effectiveRole,
            cityIds: _selectedCityIds.toList(),
          );
          
    ref.read(employeeFormProvider.notifier).saveEmployee(employeeToSave);
  }

  String get _titleText {
    switch (_currentMode) {
      case AppFormMode.create: return 'Novo Funcionário';
      case AppFormMode.edit: return 'Editar Funcionário';
      case AppFormMode.view: return 'Visualizar Funcionário';
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(employeeFormProvider, (_, next) {
      next.whenOrNull(
        data: (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Funcionário salvo com sucesso!'), backgroundColor: Colors.green),
          );
          Navigator.pop(context);
        },
        error: (error, _) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao salvar funcionário: $error'), backgroundColor: Colors.red),
          );
        },
      );
    });

    final loading = ref.watch(employeeFormProvider).isLoading;

    // Criar/editar funcionario e exclusivo de quem tem accessEmployees (admin).
    // Vendedor/cobrador nao abrem este formulario em modo de edicao/criacao.
    if (!_canManageEmployees && !_isReadOnly) {
      return const AccessBlockedScreen();
    }

    return AppFormLayout(
      title: _titleText,
      appBarColor: AppMenuColors.employees,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormStatusCard(
              value: _isActive,
              readOnly: _isReadOnly,
              title: 'Status do Funcionário',
              subtitle: 'Este funcionário está ${_isActive ? 'ativo' : 'inativo'}.',
              onChanged: (val) => setState(() => _isActive = val),
              onReadOnlyTap: _requestEdit,
            ),
            const SizedBox(height: 16),
            AppFormSection(
              icon: Icons.badge_outlined,
              title: 'Informações do Funcionário',
              child: Column(
                children: [
                  AppFormTextField(
                    controller: _nameController,
                    label: 'Nome completo',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    validator: (val) => !_isReadOnly && (val == null || val.trim().isEmpty)
                        ? 'O nome completo é obrigatório' : null,
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _emailController,
                    label: 'Email Google para acesso',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: TextInputType.emailAddress,
                    validator: _emailValidator,
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _nicknameController,
                    label: 'Apelido',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _taxIdController,
                    label: 'CPF',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CpfInputFormatter()],
                    validator: _taxIdValidator,
                  ),
                  const SizedBox(height: 12),
                  AppFormSelectField<String>(
                    label: 'Tipo de funcionário',
                    value: _role,
                    options: _roleLocked
                        ? {_role ?? EmployeeRole.salesperson: EmployeeRole.label(_role ?? EmployeeRole.salesperson)}
                        : const {
                            EmployeeRole.salesperson: 'Vendedor',
                            EmployeeRole.collector: 'Cobrador',
                            EmployeeRole.administrator: 'Administrador',
                          },
                    readOnly: _isReadOnly || _roleLocked,
                    onReadOnlyTap: _roleLocked ? null : _requestEdit,
                    onChanged: (value) {
                      if (value != null) setState(() => _role = value);
                    },
                    validator: (value) => !_isReadOnly && (value == null || value.trim().isEmpty)
                        ? 'O cargo é obrigatório'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _commissionController,
                    label: 'Comissão sobre vendas (%)',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: _commissionValidator,
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _collectionCommissionController,
                    label: 'Comissão sobre cobranças recebidas (%)',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: _commissionValidator,
                  ),
                  const SizedBox(height: 12),
                  _buildOperatingCitiesField(),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppFormActions(
              readOnly: _isReadOnly,
              loading: loading,
              saveLabel: _currentMode.isEditing ? 'ATUALIZAR' : 'SALVAR',
              onCancel: () => Navigator.pop(context),
              onSave: _save,
            ),
          ],
        ),
      ),
    );
  }
}
