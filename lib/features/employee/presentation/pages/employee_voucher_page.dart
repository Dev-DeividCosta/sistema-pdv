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
  ConsumerState<EmployeeVoucherPage> createState() => _EmployeeVoucherPageState();
}

class _EmployeeVoucherPageState extends ConsumerState<EmployeeVoucherPage> {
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
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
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

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Vales de ${widget.employee.name}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ...vouchers.map((voucher) {
                  final observations =
                      voucher.observations?.trim() ?? '';
                  final dateText = _date(
                    voucher.voucherDate,
                  );
                  final colors = Theme.of(context).colorScheme;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _edit(voucher),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 15, 10, 15),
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
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.receipt_long_outlined,
                                    color: colors.onPrimaryContainer,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'VALOR DO VALE',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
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
                                            ?.copyWith(fontWeight: FontWeight.w800),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Excluir vale',
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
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
                                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                        color: colors.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  dateText,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
                                  color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                                color: colors.onSurfaceVariant,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.5,
                                              ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      observations,
                                      style: Theme.of(context).textTheme.bodyMedium,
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

DateTime? _parse(String value) {
  final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value);
  if (match == null) return null;
  final day = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final year = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  return date.day == day && date.month == month && date.year == year ? date : null;
}

String _date(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

int _cents(String value) =>
    int.tryParse(value.replaceAll(RegExp(r'\D'), '')) ?? 0;

String _money(int cents) =>
    'R\$ ${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';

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
    final formatted = '${value ~/ 100},${(value % 100).toString().padLeft(2, '0')}';
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
