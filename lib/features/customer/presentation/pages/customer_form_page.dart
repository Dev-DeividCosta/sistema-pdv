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
import '../../../city/domain/entities/city.dart';
import '../../../city/presentation/pages/city_form_page.dart';
import '../../../city/presentation/providers/city_form_provider.dart';
import '../../domain/entities/customer.dart';
import '../providers/customer_form_provider.dart';

class CustomerFormPage extends ConsumerStatefulWidget {
  final CustomerEntity? customer;
  final AppFormMode mode;

  const CustomerFormPage({
    super.key,
    this.customer,
    this.mode = AppFormMode.create,
  });

  @override
  ConsumerState<CustomerFormPage> createState() => _CustomerFormPageState();
}

class _CustomerFormPageState extends ConsumerState<CustomerFormPage> {
  final _formKey = GlobalKey<FormState>();
  late AppFormMode _currentMode;
  late final TextEditingController _nameController;
  late final TextEditingController _nicknameController;
  late final TextEditingController _taxIdController;
  late final TextEditingController _addressController;
  late final TextEditingController _addressNumberController;
  late final TextEditingController _addressComplementController;
  late final TextEditingController _neighborhoodController;
  late final TextEditingController _postalCodeController;
  late final TextEditingController _landlinePhoneController;
  late final TextEditingController _mobilePhoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _notesController;
  String? _selectedCityId;
  late bool _isActive;

  bool get _isReadOnly => _currentMode.isReadOnly;

  @override
  void initState() {
    super.initState();
    _currentMode = widget.mode;
    final customer = widget.customer;
    _nameController = TextEditingController(text: customer?.name ?? '');
    _nicknameController = TextEditingController(text: customer?.nickname ?? '');
    _taxIdController = TextEditingController(
      text: CpfInputFormatter.format(customer?.taxId ?? ''),
    );
    _addressController = TextEditingController(text: customer?.address ?? '');
    _addressNumberController = TextEditingController(text: customer?.addressNumber ?? '');
    _addressComplementController = TextEditingController(text: customer?.addressComplement ?? '');
    _neighborhoodController = TextEditingController(text: customer?.neighborhood ?? '');
    _postalCodeController = TextEditingController(
      text: CepInputFormatter.format(customer?.postalCode ?? ''),
    );
    _landlinePhoneController = TextEditingController(
      text: TelefoneFixoInputFormatter.format(customer?.landlinePhone ?? ''),
    );
    _mobilePhoneController = TextEditingController(
      text: CelularInputFormatter.format(customer?.mobilePhone ?? ''),
    );
    _emailController = TextEditingController(text: customer?.email ?? '');
    _notesController = TextEditingController(text: customer?.notes ?? '');
    _selectedCityId = customer?.cityId;
    _isActive = customer?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _taxIdController.dispose();
    _addressController.dispose();
    _addressNumberController.dispose();
    _addressComplementController.dispose();
    _neighborhoodController.dispose();
    _postalCodeController.dispose();
    _landlinePhoneController.dispose();
    _mobilePhoneController.dispose();
    _emailController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _requestEdit() {
    if (!_isReadOnly) return;
    AppFormUtils.showEditModeDialog(
      context: context,
      onConfirm: () {
        if (!AccessControl.has(AppPermissions.editCustomer)) {
          AccessControl.pushBlocked(context);
          return;
        }
        setState(() => _currentMode = AppFormMode.edit);
      },
    );
  }

  String? _validateTaxId(String? value) {
    if (_isReadOnly || value == null || value.trim().isEmpty) return null;
    return CpfValidator.isValid(value) ? null : 'CPF inválido';
  }

  String? _validateEmail(String? value) {
    if (_isReadOnly || value == null || value.trim().isEmpty) return null;
    return EmailValidator.isValid(value) ? null : 'E-mail inválido';
  }

  String? _optionalValue(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _save() async {
    if (_isReadOnly) return;
    final requiredPermission = _currentMode.isEditing
        ? AppPermissions.editCustomer
        : AppPermissions.createCustomers;
    if (!AccessControl.has(requiredPermission)) return;
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Revise os campos destacados antes de salvar.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final current = widget.customer;
    final customerToSave = (_currentMode.isEditing && current != null)
        ? current.copyWith(
            name: _nameController.text.trim(),
            nickname: _optionalValue(_nicknameController),
            taxId: _optionalValue(_taxIdController),
            address: _optionalValue(_addressController),
            addressNumber: _optionalValue(_addressNumberController),
            addressComplement: _optionalValue(_addressComplementController),
            neighborhood: _optionalValue(_neighborhoodController),
            cityId: _selectedCityId,
            postalCode: _optionalValue(_postalCodeController),
            landlinePhone: _optionalValue(_landlinePhoneController),
            mobilePhone: _optionalValue(_mobilePhoneController),
            email: _optionalValue(_emailController),
            notes: _optionalValue(_notesController),
            isActive: _isActive,
          )
        : CustomerEntity.createNew(
            name: _nameController.text.trim(),
            nickname: _optionalValue(_nicknameController),
            taxId: _optionalValue(_taxIdController),
            address: _optionalValue(_addressController),
            addressNumber: _optionalValue(_addressNumberController),
            addressComplement: _optionalValue(_addressComplementController),
            neighborhood: _optionalValue(_neighborhoodController),
            cityId: _selectedCityId,
            postalCode: _optionalValue(_postalCodeController),
            landlinePhone: _optionalValue(_landlinePhoneController),
            mobilePhone: _optionalValue(_mobilePhoneController),
            email: _optionalValue(_emailController),
            notes: _optionalValue(_notesController),
            isActive: _isActive,
          );
    await ref.read(customerFormProvider.notifier).saveCustomer(customerToSave);
  }

  Future<void> _openCityRegistration() async {
    if (_isReadOnly) return;

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CityFormPage()),
    );

    if (!mounted) return;
    ref.invalidate(citiesStreamProvider);
  }

  String get _titleText {
    switch (_currentMode) {
      case AppFormMode.create:
        return 'Novo Cliente';
      case AppFormMode.edit:
        return 'Editar Cliente';
      case AppFormMode.view:
        return 'Visualizar Cliente';
    }
  }

  Widget _buildCityField() {
    final citiesAsync = ref.watch(citiesStreamProvider);
    return citiesAsync.when(
      loading: () => const InputDecorator(
        decoration: InputDecoration(labelText: 'Cidade'),
        child: LinearProgressIndicator(),
      ),
      error: (error, stack) => InputDecorator(
        decoration: const InputDecoration(labelText: 'Cidade'),
        child: Text('Erro ao carregar cidades: $error'),
      ),
      data: (cities) {
        final activeCities = cities.where((city) => city.isActive).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        final options = <String, String>{
          for (final CityEntity city in activeCities) city.id: '${city.name} - ${city.state}',
        };
        final selectedCityId = options.containsKey(_selectedCityId) ? _selectedCityId : null;
        return AppFormSelectField<String>(
          label: 'Cidade',
          value: selectedCityId,
          options: options,
          readOnly: _isReadOnly,
          onReadOnlyTap: _requestEdit,
          sheetTitle: 'Selecione a Cidade',
          validator: (value) =>
              !_isReadOnly && value == null ? 'A cidade é obrigatória' : null,
          onChanged: (value) => setState(() => _selectedCityId = value),
          action: _isReadOnly
              ? null
              : AppFormSelectAction(
                  label: 'Cadastrar nova cidade',
                  icon: Icons.add_location_alt_outlined,
                  onPressed: _openCityRegistration,
                ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final requiredPermission = switch (_currentMode) {
      AppFormMode.create => AppPermissions.createCustomers,
      AppFormMode.edit => AppPermissions.editCustomer,
      AppFormMode.view => AppPermissions.viewCustomerDetails,
    };
    if (!AccessControl.has(requiredPermission)) {
      return const AccessBlockedScreen();
    }
    ref.listen(customerFormProvider, (_, next) {
      next.whenOrNull(
        data: (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cliente salvo com sucesso!'), backgroundColor: Colors.green),
          );
          Navigator.pop(context);
        },
        error: (error, stack) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao salvar cliente: $error'), backgroundColor: Colors.red),
          );
        },
      );
    });

    final loading = ref.watch(customerFormProvider).isLoading;
    return AppFormLayout(
      title: _titleText,
      appBarColor: AppMenuColors.customer,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormStatusCard(
              value: _isActive,
              readOnly: _isReadOnly,
              title: 'Status do Cliente',
              subtitle: 'Este cliente está ${_isActive ? 'ativo' : 'inativo'}.',
              onChanged: (value) => setState(() => _isActive = value),
              onReadOnlyTap: _requestEdit,
            ),
            const SizedBox(height: 16),
            AppFormSection(
              icon: Icons.person_outline,
              title: 'Informações do Cliente',
              child: Column(
                children: [
                  AppFormTextField(
                    controller: _nameController,
                    label: 'Nome',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    validator: (value) => !_isReadOnly && (value == null || value.trim().isEmpty)
                        ? 'O nome é obrigatório'
                        : null,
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
                    validator: _validateTaxId,
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _notesController,
                    label: 'Observações',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    maxLines: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppFormSection(
              icon: Icons.location_on_outlined,
              title: 'Endereço do Cliente',
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: AppFormTextField(
                          controller: _addressController,
                          label: 'Rua',
                          readOnly: _isReadOnly,
                          onReadOnlyTap: _requestEdit,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppFormTextField(
                          controller: _addressNumberController,
                          label: 'Nº',
                          readOnly: _isReadOnly,
                          onReadOnlyTap: _requestEdit,
                          keyboardType: TextInputType.text,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _addressComplementController,
                    label: 'Complemento',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _neighborhoodController,
                    label: 'Bairro',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                  ),
                  const SizedBox(height: 12),
                  _buildCityField(),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _postalCodeController,
                    label: 'CEP',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CepInputFormatter()],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppFormSection(
              icon: Icons.phone_outlined,
              title: 'Contato do Cliente',
              child: Column(
                children: [
                  AppFormTextField(
                    controller: _landlinePhoneController,
                    label: 'Telefone Fixo',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [TelefoneFixoInputFormatter()],
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _mobilePhoneController,
                    label: 'Celular',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [CelularInputFormatter()],
                  ),
                  const SizedBox(height: 12),
                  AppFormTextField(
                    controller: _emailController,
                    label: 'E-mail',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    keyboardType: TextInputType.emailAddress,
                    validator: _validateEmail,
                  ),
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
