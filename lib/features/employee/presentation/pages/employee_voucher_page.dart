import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../../../core/widgets/forms/app_form_layout.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employee_voucher.dart';
import '../providers/employee_voucher_provider.dart';

class EmployeeVoucherPage extends ConsumerStatefulWidget {
  final EmployeeEntity employee;

  const EmployeeVoucherPage({super.key, required this.employee});

  @override
  ConsumerState<EmployeeVoucherPage> createState() =>
      _EmployeeVoucherPageState();
}

class _EmployeeVoucherPageState extends ConsumerState<EmployeeVoucherPage> {
  DateTime? _startDate;
  DateTime? _endDate;
  late final TextEditingController _startDateController =
      TextEditingController();
  late final TextEditingController _endDateController = TextEditingController();

  bool get _hasDateFilter =>
      _startDateController.text.trim().isNotEmpty ||
      _endDateController.text.trim().isNotEmpty;

  bool get _hasInvalidDateInput =>
      (_startDateController.text.trim().isNotEmpty && _startDate == null) ||
      (_endDateController.text.trim().isNotEmpty && _endDate == null);

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  void _clearDateFilter() {
    setState(() {
      _startDate = null;
      _endDate = null;
      _startDateController.clear();
      _endDateController.clear();
    });
  }

  void _setDateRange(DateTime start, DateTime end) {
    setState(() {
      _startDate = _dateOnly(start);
      _endDate = _dateOnly(end);
      _startDateController.text = _date(_startDate!);
      _endDateController.text = _date(_endDate!);
    });
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? _endDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Selecionar data inicial',
      cancelText: 'CANCELAR',
      confirmText: 'OK',
    );
    if (picked == null || !mounted) return;

    final normalized = _dateOnly(picked);
    setState(() {
      _startDate = normalized;
      _startDateController.text = _date(normalized);
      if (_endDate != null && _endDate!.isBefore(normalized)) {
        _endDate = normalized;
        _endDateController.text = _date(normalized);
      }
    });
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Selecionar data final',
      cancelText: 'CANCELAR',
      confirmText: 'OK',
    );
    if (picked == null || !mounted) return;

    final normalized = _dateOnly(picked);
    setState(() {
      _endDate = normalized;
      _endDateController.text = _date(normalized);
      if (_startDate != null && _startDate!.isAfter(normalized)) {
        _startDate = normalized;
        _startDateController.text = _date(normalized);
      }
    });
  }

  List<EmployeeVoucherEntity> _filterVouchers(
    List<EmployeeVoucherEntity> vouchers,
  ) {
    if (_hasInvalidDateInput) return const [];
    if (!_hasDateFilter) return vouchers;
    return vouchers.where((voucher) {
      final date = _dateOnly(voucher.voucherDate);
      if (_startDate != null && date.isBefore(_startDate!)) return false;
      if (_endDate != null && date.isAfter(_endDate!)) return false;
      return true;
    }).toList();
  }

  String _activePeriodLabel() {
    if (_hasInvalidDateInput) return 'Data inválida';
    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      return 'Período inválido';
    }
    if (_startDate != null && _endDate != null) {
      if (_isSameDay(_startDate, _endDate)) {
        return 'Em ${_date(_startDate!)}';
      }
      return '${_date(_startDate!)} até ${_date(_endDate!)}';
    }
    if (_startDate != null) {
      return 'A partir de ${_date(_startDate!)}';
    }
    if (_endDate != null) {
      return 'Até ${_date(_endDate!)}';
    }
    return 'Todos os períodos';
  }

  Future<void> _edit([EmployeeVoucherEntity? item]) async {
    final existingDate = item?.voucherDate.toIso8601String();
    final dateController = TextEditingController(
      text: existingDate == null
          ? _date(DateTime.now())
          : _date(DateTime.parse(existingDate).toLocal()),
    );
    final amountController = TextEditingController(
      text: item == null ? '' : _inputMoney(item.amountCents),
    );
    final observationsController = TextEditingController(
      text: item?.observations ?? '',
    );
    var closing = false;

    void submit(BuildContext formContext) {
      if (closing || !Form.of(formContext).validate()) return;
      closing = true;
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (formContext.mounted) Navigator.pop(formContext, true);
      });
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(sheetContext).viewInsets.bottom + 24,
        ),
        child: Form(
          child: Builder(
            builder: (formContext) => SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    item == null ? 'Registrar vale' : 'Editar vale',
                    style: Theme.of(formContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: dateController,
                    keyboardType: TextInputType.datetime,
                    textInputAction: TextInputAction.next,
                    onFieldSubmitted: (_) => submit(formContext),
                    inputFormatters: [_DateFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Data',
                      hintText: 'DD/MM/AAAA',
                    ),
                    validator: (value) => _parse(value ?? '') == null
                        ? 'Informe uma data válida.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [_MoneyFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Valor',
                      prefixText: 'R\$ ',
                    ),
                    validator: (value) => _cents(value ?? '') <= 0
                        ? 'Informe um valor maior que zero.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: observationsController,
                    minLines: 3,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(
                      labelText: 'Observações',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => submit(formContext),
                    child: Text(item == null ? 'SALVAR' : 'ATUALIZAR'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (saved == true && mounted) {
      final parsedDate = _parse(dateController.text)!;
      final id = item?.id ?? generateUuidV4();
      final observations = observationsController.text.trim();
      await ref.read(employeeVoucherRepositoryProvider).saveVoucher(
            EmployeeVoucherEntity(
              id: id,
              employeeId: widget.employee.id,
              voucherDate: parsedDate,
              amountCents: _cents(amountController.text),
              observations: observations.isEmpty ? null : observations,
              createdAt: item?.createdAt ?? DateTime.now().toUtc(),
            ),
          );
    }

    Future.delayed(const Duration(milliseconds: 300), () {
      dateController.dispose();
      amountController.dispose();
      observationsController.dispose();
    });
  }

  Future<void> _delete(String id) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir vale?'),
        content: const Text('Essa ação não pode ser desfeita.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCELAR'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('EXCLUIR'),
          ),
        ],
      ),
    );

    if (yes == true) {
      await ref.read(employeeVoucherRepositoryProvider).deleteVoucher(id);
    }
  }

  Widget _buildSummaryCard(
    BuildContext context, {
    required int totalCents,
    required int filteredCount,
    required int totalCount,
  }) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final countLabel = filteredCount == 1 ? '1 vale' : '$filteredCount vales';
    final countDetail = _hasDateFilter
        ? '$countLabel de $totalCount'
        : countLabel;

    return Card(
      margin: EdgeInsets.zero,
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: colors.onPrimaryContainer.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.payments_outlined,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _hasDateFilter ? 'TOTAL NO PERÍODO' : 'TOTAL EM VALES',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.onPrimaryContainer.withValues(alpha: 0.8),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _money(totalCents),
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$countDetail • ${_activePeriodLabel()}',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onPrimaryContainer.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateFilterCard(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final now = DateTime.now();
    final today = _dateOnly(now);
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final thisMonthEnd = DateTime(now.year, now.month + 1, 0);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthEnd = DateTime(now.year, now.month, 0);
    final last30Start = today.subtract(const Duration(days: 29));

    final isThisMonth =
        _isSameDay(_startDate, thisMonthStart) &&
        _isSameDay(_endDate, thisMonthEnd);
    final isLastMonth =
        _isSameDay(_startDate, lastMonthStart) &&
        _isSameDay(_endDate, lastMonthEnd);
    final isLast30Days =
        _isSameDay(_startDate, last30Start) && _isSameDay(_endDate, today);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.filter_alt_outlined,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Filtrar por data',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_hasDateFilter)
                  TextButton.icon(
                    onPressed: _clearDateFilter,
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Limpar'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _DateFilterField(
                    label: 'Data inicial',
                    controller: _startDateController,
                    placeholder: 'DD/MM/AAAA',
                    onChanged: (value) =>
                        setState(() => _startDate = _parse(value)),
                    onPick: _pickStartDate,
                    onClear: _startDateController.text.isEmpty
                        ? null
                        : () => setState(() {
                              _startDate = null;
                              _startDateController.clear();
                            }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DateFilterField(
                    label: 'Data final',
                    controller: _endDateController,
                    placeholder: 'DD/MM/AAAA',
                    onChanged: (value) =>
                        setState(() => _endDate = _parse(value)),
                    onPick: _pickEndDate,
                    onClear: _endDateController.text.isEmpty
                        ? null
                        : () => setState(() {
                              _endDate = null;
                              _endDateController.clear();
                            }),
                  ),
                ),
              ],
            ),
            if (_hasInvalidDateInput) ...[
              const SizedBox(height: 8),
              Text(
                'Digite uma data válida no formato DD/MM/AAAA.',
                style: textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ] else if (_startDate != null &&
                _endDate != null &&
                _endDate!.isBefore(_startDate!)) ...[
              const SizedBox(height: 8),
              Text(
                'A data final deve ser igual ou posterior à data inicial.',
                style: textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: !_hasDateFilter,
                  onSelected: (_) => _clearDateFilter(),
                ),
                ChoiceChip(
                  label: const Text('Este mês'),
                  selected: isThisMonth,
                  onSelected: (_) =>
                      _setDateRange(thisMonthStart, thisMonthEnd),
                ),
                ChoiceChip(
                  label: const Text('Mês anterior'),
                  selected: isLastMonth,
                  onSelected: (_) =>
                      _setDateRange(lastMonthStart, lastMonthEnd),
                ),
                ChoiceChip(
                  label: const Text('Últimos 30 dias'),
                  selected: isLast30Days,
                  onSelected: (_) => _setDateRange(last30Start, today),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppFormLayout(
        title: 'Histórico de vales',
        appBarColor: AppMenuColors.employees,
        child: ref.watch(employeeVouchersProvider(widget.employee.id)).when(
              data: (vouchers) {
                if (vouchers.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Nenhum vale registrado.'),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => _edit(),
                          icon: const Icon(Icons.add),
                          label: const Text('REGISTRAR VALE'),
                        ),
                      ],
                    ),
                  );
                }

                final filteredVouchers = _filterVouchers(vouchers);
                final totalCents = filteredVouchers.fold<int>(
                  0,
                  (sum, voucher) => sum + voucher.amountCents,
                );
                final colors = Theme.of(context).colorScheme;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Vales de ${widget.employee.name}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    _buildSummaryCard(
                      context,
                      totalCents: totalCents,
                      filteredCount: filteredVouchers.length,
                      totalCount: vouchers.length,
                    ),
                    const SizedBox(height: 12),
                    _buildDateFilterCard(context),
                    const SizedBox(height: 14),
                    if (filteredVouchers.isEmpty)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 24,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.event_busy_outlined,
                                size: 32,
                                color: colors.onSurfaceVariant,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Nenhum vale encontrado no período selecionado.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _clearDateFilter,
                                icon: const Icon(Icons.filter_alt_off_outlined),
                                label: const Text('LIMPAR FILTRO'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...filteredVouchers.map((voucher) {
                        final observations = voucher.observations?.trim() ?? '';
                        final dateText = _date(voucher.voucherDate);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _edit(voucher),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                15,
                                10,
                                15,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: colors.primaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.receipt_long_outlined,
                                          color: colors.onPrimaryContainer,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'VALOR DO VALE',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        colors.onSurfaceVariant,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.6,
                                                  ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _money(voucher.amountCents),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Excluir vale',
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                        onPressed: () => _delete(voucher.id),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today_outlined,
                                        size: 16,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Data',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        dateText,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ],
                                  ),
                                  if (observations.isNotEmpty) ...[
                                    const SizedBox(height: 13),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceContainerHighest
                                            .withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.notes_rounded,
                                                size: 16,
                                                color: colors.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 7),
                                              Text(
                                                'OBSERVAÇÕES',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: colors
                                                          .onSurfaceVariant,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      letterSpacing: 0.5,
                                                    ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            observations,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _edit(),
                      icon: const Icon(Icons.add),
                      label: const Text('REGISTRAR VALE'),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) =>
                  Center(child: Text('Erro ao carregar vales: $error')),
            ),
      );
}

class _DateFilterField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String placeholder;
  final ValueChanged<String> onChanged;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  const _DateFilterField({
    required this.label,
    required this.controller,
    required this.placeholder,
    required this.onChanged,
    required this.onPick,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.datetime,
      inputFormatters: [_DateFormatter()],
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: placeholder,
        prefixIcon: IconButton(
          tooltip: 'Selecionar data no calendário',
          onPressed: onPick,
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        suffixIcon: onClear == null
            ? null
            : IconButton(
                tooltip: 'Limpar data',
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
              ),
      ),
    );
  }
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool _isSameDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

DateTime? _parse(String value) {
  final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value);
  if (match == null) return null;
  final day = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final year = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  return date.day == day && date.month == month && date.year == year
      ? date
      : null;
}

String _date(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

int _cents(String value) =>
    int.tryParse(value.replaceAll(RegExp(r'\D'), '')) ?? 0;

String _money(int cents) {
  final negative = cents < 0;
  final absCents = cents.abs();
  final integerPart = (absCents ~/ 100).toString();
  final decimalPart = (absCents % 100).toString().padLeft(2, '0');
  final buffer = StringBuffer();
  for (var i = 0; i < integerPart.length; i++) {
    final remaining = integerPart.length - i;
    buffer.write(integerPart[i]);
    if (remaining > 1 && remaining % 3 == 1) {
      buffer.write('.');
    }
  }
  return '${negative ? '-' : ''}R\$ $buffer,$decimalPart';
}

String _inputMoney(int cents) =>
    '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';

class _DateFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length && index < 8; index++) {
      if (index == 2 || index == 4) buffer.write('/');
      buffer.write(digits[index]);
    }
    return TextEditingValue(
      text: buffer.toString(),
      selection: TextSelection.collapsed(offset: buffer.length),
    );
  }
}

class _MoneyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final value = int.parse(digits);
    final formatted =
        '${value ~/ 100},${(value % 100).toString().padLeft(2, '0')}';
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
