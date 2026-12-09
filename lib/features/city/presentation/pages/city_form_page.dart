import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_form_utils.dart';
import '../../../../core/widgets/forms/app_form_layout.dart';
import '../../../../core/widgets/forms/app_form_select_field.dart';
import '../../../../core/widgets/forms/app_form_status_card.dart';
import '../../../../core/widgets/forms/app_form_text_field.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../../domain/entities/city.dart';
import '../../domain/utils/city_name_utils.dart';
import '../providers/city_form_provider.dart';

class CityFormPage extends ConsumerStatefulWidget {
  final CityEntity? city;
  final AppFormMode mode;

  const CityFormPage({
    super.key,
    this.city,
    this.mode = AppFormMode.create,
  });

  @override
  ConsumerState<CityFormPage> createState() => _CityFormPageState();
}

class _CityFormPageState extends ConsumerState<CityFormPage> {
  final _formKey = GlobalKey<FormState>();

  late AppFormMode _currentMode;
  late final TextEditingController _nameController;
  String? _selectedState;
  late bool _isActive;

  bool get _isReadOnly => _currentMode.isReadOnly;

  @override
  void initState() {
    super.initState();
    _currentMode = widget.mode;

    final city = widget.city;
    _nameController = TextEditingController(text: city?.name ?? '');

    final initialState = city?.state;
    if (initialState != null && AppConstants.estadosBrasil.containsKey(initialState)) {
      _selectedState = initialState;
    }

    _isActive = city?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _requestEdit() {
    if (!_isReadOnly) return;
    AppFormUtils.showEditModeDialog(
      context: context,
      onConfirm: () => setState(() => _currentMode = AppFormMode.edit),
    );
  }

  void _save() {
    if (_isReadOnly || !_formKey.currentState!.validate()) return;

    final current = widget.city;
    final normalizedName = CityNameUtils.normalizeForSave(_nameController.text);
    final cityToSave = (_currentMode.isEditing && current != null)
        ? current.copyWith(
            name: normalizedName,
            state: _selectedState ?? '',
            isActive: _isActive,
          )
        : CityEntity.createNew(
            name: normalizedName,
            state: _selectedState ?? '',
            isActive: _isActive,
          );

    ref.read(cityFormProvider.notifier).saveCity(cityToSave);
  }

  String get _titleText {
    switch (_currentMode) {
      case AppFormMode.create:
        return 'Nova Cidade';
      case AppFormMode.edit:
        return 'Editar Cidade';
      case AppFormMode.view:
        return 'Visualizar Cidade';
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(cityFormProvider, (_, next) {
      next.whenOrNull(
        data: (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cidade salva com sucesso!'),
              backgroundColor: AppMenuColors.city,
            ),
          );
          Navigator.pop(context);
        },
      );
    });

    final loading = ref.watch(cityFormProvider).isLoading;

    return AppFormLayout(
      title: _titleText,
      appBarColor: AppMenuColors.city,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormStatusCard(
              value: _isActive,
              readOnly: _isReadOnly,
              title: 'Status da Cidade',
              subtitle: 'Esta cidade está ${_isActive ? 'ativa' : 'inativa'}.',
              onChanged: (value) => setState(() => _isActive = value),
              onReadOnlyTap: _requestEdit,
            ),
            const SizedBox(height: 16),
            _CityFormSection(
              icon: Icons.location_city,
              title: 'Informações da Cidade',
              child: Column(
                children: [
                  AppFormTextField(
                    controller: _nameController,
                    label: 'Nome',
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    validator: (value) => !_isReadOnly &&
                            (value == null || value.trim().isEmpty)
                        ? 'O nome é obrigatório'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  AppFormSelectField<String>(
                    label: 'Estado',
                    value: _selectedState,
                    options: AppConstants.estadosBrasil,
                    readOnly: _isReadOnly,
                    onReadOnlyTap: _requestEdit,
                    sheetTitle: 'Selecione o Estado',
                    onChanged: (value) => setState(() => _selectedState = value),
                    validator: (value) => !_isReadOnly &&
                            (value == null || value.isEmpty)
                        ? 'O estado é obrigatório'
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _CityFormActions(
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

class _CityFormSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _CityFormSection({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF383838),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _CityFormActions extends StatelessWidget {
  final bool readOnly;
  final bool loading;
  final String saveLabel;
  final VoidCallback? onCancel;
  final VoidCallback? onSave;

  const _CityFormActions({
    required this.readOnly,
    required this.loading,
    required this.saveLabel,
    this.onCancel,
    this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    if (readOnly) {
      return ElevatedButton(
        onPressed: onCancel,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppMenuColors.city,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        child: const Text('VOLTAR'),
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: loading ? null : onCancel,
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            child: const Text('CANCELAR'),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: ElevatedButton(
            onPressed: loading ? null : onSave,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppMenuColors.city,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(saveLabel),
          ),
        ),
      ],
    );
  }
}
