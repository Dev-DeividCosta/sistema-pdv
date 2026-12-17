import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../features/auth/presentation/access_blocked_screen.dart';
import '../../../../core/widgets/forms/app_form_components.dart';
import '../../../../core/widgets/forms/app_form_layout.dart';
import '../../../../core/widgets/forms/app_form_select_field.dart';
import '../../../employee/domain/entities/employee.dart';
import '../../../employee/presentation/providers/employee_provider.dart';
import '../../../sale/domain/entities/sale_status.dart';
import '../../domain/entities/financial_city.dart';
import '../../domain/entities/financial_query.dart';
import '../providers/financial_provider.dart';
import 'financial_results_page.dart';

const _allEmployeesValue = '__all_employees__';
const _allCitiesValue = '__all_cities__';

class FinancialEmployeeReportPage extends ConsumerStatefulWidget {
  final String? restrictedEmployeeId;
  final List<String> restrictedCityIds;

  const FinancialEmployeeReportPage({
    super.key,
    this.restrictedEmployeeId,
    this.restrictedCityIds = const [],
  });

  @override
  ConsumerState<FinancialEmployeeReportPage> createState() => _FinancialEmployeeReportPageState();
}

class _FinancialEmployeeReportPageState extends ConsumerState<FinancialEmployeeReportPage> {
  late final TextEditingController _startDateController;
  late final TextEditingController _endDateController;
  late String _selectedEmployeeId;
  late String _selectedCityId;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _startDateController = TextEditingController();
    _endDateController = TextEditingController(
      text: _formatDate(DateTime(today.year, today.month, today.day)),
    );
    _selectedEmployeeId = widget.restrictedEmployeeId ?? _allEmployeesValue;
    _selectedCityId = _allCitiesValue;
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.restrictedEmployeeId != null && widget.restrictedCityIds.isEmpty) {
      return const AccessBlockedScreen(
        message: 'Nenhuma cidade está atribuída ao seu perfil financeiro.',
      );
    }
    final employeesAsync = ref.watch(employeesStreamProvider);
    final citiesAsync = ref.watch(financialCitiesProvider);
    final startDate = _parseDate(_startDateController.text);
    final endDate = _parseDate(_endDateController.text);
    final canContinue = startDate != null &&
        endDate != null &&
        !endDate.isBefore(startDate) &&
        employeesAsync.hasValue &&
        citiesAsync.hasValue;

    return AppFormLayout(
      title: 'Relatório Financeiro',
      appBarColor: AppMenuColors.company,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(
              'Selecione o período e os filtros para consultar o relatório financeiro.',
              style: TextStyle(color: Colors.white70, height: 1.4),
            ),
          ),
          AppFormSection(
            icon: Icons.people_alt_outlined,
            title: 'Filtros do relatório',
            child: Column(
              children: [
                employeesAsync.when(
                  loading: () => const InputDecorator(
                    decoration: InputDecoration(labelText: 'Funcionário'),
                    child: LinearProgressIndicator(),
                  ),
                  error: (error, _) => _LoadErrorField(
                    label: 'Não foi possível carregar funcionários.',
                    onRetry: () => ref.invalidate(employeesStreamProvider),
                  ),
                  data: (employees) => _buildEmployeeSelect(
                    employees
                        .where((employee) => employee.isActive)
                        .where((employee) => widget.restrictedEmployeeId == null ||
                            employee.id == widget.restrictedEmployeeId)
                        .toList(),
                  ),
                ),
                const SizedBox(height: 12),
                citiesAsync.when(
                  loading: () => const InputDecorator(
                    decoration: InputDecoration(labelText: 'Cidade'),
                    child: LinearProgressIndicator(),
                  ),
                  error: (error, _) => _LoadErrorField(
                    label: 'Não foi possível carregar cidades.',
                    onRetry: () => ref.invalidate(financialCitiesProvider),
                  ),
                  data: (cities) => _buildCitySelect(
                    widget.restrictedCityIds.isEmpty
                        ? cities
                        : cities
                            .where((city) => widget.restrictedCityIds.contains(city.id))
                            .toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppFormSection(
            icon: Icons.date_range_outlined,
            title: 'Período',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    _QuickRangeButton(
                      label: 'Este mês',
                      onPressed: () {
                        final now = DateTime.now();
                        _setRange(DateTime(now.year, now.month, 1), now);
                      },
                    ),
                    _QuickRangeButton(
                      label: 'Últimos 30 dias',
                      onPressed: () {
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        _setRange(today.subtract(const Duration(days: 29)), today);
                      },
                    ),
                    _QuickRangeButton(
                      label: 'Este ano',
                      onPressed: () {
                        final now = DateTime.now();
                        _setRange(DateTime(now.year, 1, 1), now);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DateInputField(
                        label: 'Data inicial',
                        controller: _startDateController,
                        icon: Icons.calendar_today_outlined,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _DateInputField(
                        label: 'Data final',
                        controller: _endDateController,
                        icon: Icons.event_available_outlined,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                if (startDate == null || endDate == null) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Digite as datas no formato DD/MM/AAAA.',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                  ),
                ] else if (endDate.isBefore(startDate)) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'A data final deve ser igual ou posterior à data inicial.',
                    style: TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: canContinue
                  ? () => _openResults(
                        employeesAsync.valueOrNull ?? const [],
                        citiesAsync.valueOrNull ?? const [],
                      )
                  : null,
              icon: const Icon(Icons.query_stats_outlined),
              label: const Text('VER RESULTADOS'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppMenuColors.company,
                disabledBackgroundColor: Colors.grey[700],
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeeSelect(List<EmployeeEntity> employees) {
    final active = <String, String>{
      if (widget.restrictedEmployeeId == null)
        _allEmployeesValue: 'Todos os funcionários',
    };
    for (final employee in employees) {
      final nickname = employee.nickname?.trim() ?? '';
      final displayName = nickname.isNotEmpty
          ? '$nickname - ${employee.name}'
          : employee.name;
      active[employee.id] = displayName;
    }
    if (!active.containsKey(_selectedEmployeeId) && widget.restrictedEmployeeId == null) {
      _selectedEmployeeId = _allEmployeesValue;
    }
    return AppFormSelectField<String>(
      label: 'Funcionário',
      value: _selectedEmployeeId,
      options: active,
      sheetTitle: 'Selecione o funcionário',
      primaryColor: AppMenuColors.company,
      readOnly: widget.restrictedEmployeeId != null,
      onChanged: widget.restrictedEmployeeId == null ? (value) {
        if (value != null) setState(() => _selectedEmployeeId = value);
      } : null,
    );
  }

  Widget _buildCitySelect(List<FinancialCity> cities) {
    final options = <String, String>{
      if (widget.restrictedCityIds.isEmpty ||
          widget.restrictedCityIds.toSet().length > 1)
        _allCitiesValue: 'Todas as cidades',
    };
    for (final city in cities) {
      options[city.id] = city.displayName;
    }
    if (!options.containsKey(_selectedCityId)) {
      _selectedCityId = widget.restrictedCityIds.isNotEmpty && cities.isNotEmpty
          ? cities.first.id
          : _allCitiesValue;
    }
    return AppFormSelectField<String>(
      label: 'Cidade',
      value: _selectedCityId,
      options: options,
      sheetTitle: 'Selecione a cidade',
      primaryColor: AppMenuColors.company,
      readOnly: widget.restrictedCityIds.toSet().length == 1,
      onChanged: widget.restrictedCityIds.toSet().length == 1 ? null : (value) {
        if (value != null) setState(() => _selectedCityId = value);
      },
    );
  }

  void _setRange(DateTime start, DateTime end) => setState(() {
        _startDateController.text = _formatDate(start);
        _endDateController.text = _formatDate(end);
      });

  DateTime? _parseDate(String value) {
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value.trim());
    if (match == null) return null;
    final day = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final year = int.tryParse(match.group(3)!);
    if (day == null || month == null || year == null || year == 0) return null;
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) return null;
    return date;
  }

  void _openResults(List<EmployeeEntity> employees, List<FinancialCity> cities) {
    final startDate = _parseDate(_startDateController.text);
    final endDate = _parseDate(_endDateController.text);
    if (startDate == null || endDate == null || endDate.isBefore(startDate)) return;

    final selectedEmployee = _selectedEmployeeId == _allEmployeesValue
        ? null
        : employees.where((employee) => employee.id == _selectedEmployeeId).firstOrNull;
    final selectedCity = _selectedCityId == _allCitiesValue
        ? null
        : cities.where((city) => city.id == _selectedCityId).firstOrNull;
    final isCityMode = selectedEmployee == null;

    final query = FinancialQuery(
      cityId: selectedCity?.id,
      allowedCityIds: selectedCity == null && widget.restrictedEmployeeId != null
          ? widget.restrictedCityIds
          : const [],
      employeeId: selectedEmployee?.id,
      startDate: startDate,
      endDate: endDate,
      statuses: [
        ...SaleStatus.values.map((status) => status.value),
        'voucher',
      ],
    );

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FinancialResultsPage(
          query: query,
          cityLabel: selectedCity?.displayName ?? 'Todas as cidades',
          employeeLabel: selectedEmployee == null
              ? 'Todos os tipos'
              : EmployeeRole.label(selectedEmployee.role),
          commissionPercent: selectedEmployee?.commissionPercent ?? 10,
          collectionCommissionPercent:
              selectedEmployee?.collectionCommissionPercent ?? 10,
          cityMode: isCityMode,
        ),
      ),
    );
  }
}

class _LoadErrorField extends StatelessWidget {
  final String label;
  final VoidCallback onRetry;

  const _LoadErrorField({required this.label, required this.onRetry});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(color: Colors.white70))),
          IconButton(
            tooltip: 'Tentar novamente',
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, color: Colors.white70),
          ),
        ],
      );
}

class _DateInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final ValueChanged<String> onChanged;

  const _DateInputField({
    required this.label,
    required this.controller,
    required this.icon,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: TextInputType.datetime,
        inputFormatters: const [_DateSlashInputFormatter()],
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          hintText: 'DD/MM/AAAA',
          hintStyle: const TextStyle(color: Colors.white38),
          labelStyle: const TextStyle(color: Colors.white70),
          prefixIcon: Icon(icon, color: Colors.white54, size: 19),
          filled: true,
          fillColor: const Color(0xFF424242),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      );
}

class _DateSlashInputFormatter extends TextInputFormatter {
  const _DateSlashInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 8) digits = digits.substring(0, 8);
    final formatted = _applyDateMask(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  String _applyDateMask(String digits) {
    if (digits.length < 2) return digits;
    final day = digits.substring(0, 2);
    if (digits.length == 2) return '$day/';
    final monthEnd = digits.length < 4 ? digits.length : 4;
    final month = digits.substring(2, monthEnd);
    if (digits.length < 4) return '$day/$month';
    return '$day/$month/${digits.substring(4)}';
  }
}

class _QuickRangeButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _QuickRangeButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white70,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          visualDensity: VisualDensity.compact,
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      );
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
