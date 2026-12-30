import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/forms/app_form_select_field.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../../customer/domain/entities/customer.dart';
import '../../../customer/presentation/pages/customer_form_page.dart';
import '../../../customer/presentation/providers/customer_form_provider.dart';
import '../../../employee/domain/entities/employee.dart';
import '../../../employee/presentation/pages/employee_form_page.dart';
import '../../../employee/presentation/providers/employee_provider.dart';
import '../../../company/domain/entities/company.dart';
import '../../../company/presentation/providers/company_provider.dart';
import '../../../payment_method/domain/entities/payment_method.dart';
import '../../../payment_method/presentation/pages/payment_method_form_page.dart';
import '../../../payment_method/presentation/providers/payment_method_provider.dart';
import 'sale_completed_page.dart';
import '../../../product/presentation/pages/product_form_page.dart';

import '../../domain/entities/sale.dart';
import '../providers/sale_provider.dart';
import '../widgets/product_search_field.dart';
import '../widgets/sale_cart.dart';
import '../widgets/sale_total_card.dart';

class SalePage extends ConsumerStatefulWidget {
  final CustomerEntity? initialCustomer;
  final bool lockAssignment;

  const SalePage({
    super.key,
    this.initialCustomer,
    this.lockAssignment = false,
  });

  @override
  ConsumerState<SalePage> createState() => _SalePageState();
}

class _SalePageState extends ConsumerState<SalePage> {
  static const OutlineInputBorder _focusBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
    borderSide: BorderSide(color: Color(0xB310B981), width: 2),
  );

  final _discountController = TextEditingController();
  final _entryController = TextEditingController();
  final _installmentsController = TextEditingController();
  final _saleDateController = TextEditingController();
  final _saleTimeController = TextEditingController();
  String? _entryPaymentMethodId;
  SaleDraft? _pendingDraft;
  CustomerEntity? _pendingCustomer;
  EmployeeEntity? _pendingEmployee;
  CompanyEntity? _pendingCompany;
  bool _registerButtonFocused = false;

  bool get _canAssignEmployee =>
      !widget.lockAssignment || AccessControl.current.isAdmin;

  void _focusNextField() => FocusScope.of(context).nextFocus();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _saleDateController.text = _formatDate(now);
    _saleTimeController.text = _formatTime(now);
    final customer = widget.initialCustomer;
    if (customer != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(saleCartProvider.notifier).setCustomerId(customer.id);
      });
    }
  }

  @override
  void dispose() {
    _discountController.dispose();
    _entryController.dispose();
    _installmentsController.dispose();
    _saleDateController.dispose();
    _saleTimeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(completeSaleProvider, (_, next) {
      next.whenOrNull(
        data: (_) {
          if (!mounted) return;
          _discountController.clear();
          _entryController.clear();
          _entryPaymentMethodId = null;
          _installmentsController.text = '1';
          final draft = _pendingDraft;
          if (draft == null || !mounted) return;

          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => SaleCompletedPage(
                draft: draft,
                customer: _pendingCustomer,
                employee: _pendingEmployee,
                company: _pendingCompany,
              ),
            ),
          );
        },
        error: (error, _) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Não foi possível registrar a venda: $error'),
              backgroundColor: Colors.red,
            ),
          );
        },
      );
    });

    final productsAsync = ref.watch(saleProductsStreamProvider);
    final customersAsync = ref.watch(customersStreamProvider);
    final employeesAsync = ref.watch(employeesStreamProvider);
    final companyAsync = ref.watch(companyProvider);
    final paymentMethodsAsync = ref.watch(paymentMethodsStreamProvider);

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF171717),
      appBar: const AppAppBar(
        title: 'Nova Venda',
        backgroundColor: AppMenuColors.sale,
      ),
      bottomNavigationBar: ExcludeFocus(
        child: AppNavigationBar(
          contextualAction: ContextualActionButton(
            label: 'Produto',
            icon: Icons.add,
            backgroundColor: AppMenuColors.products,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProductFormPage()),
            ),
          ),
        ),
      ),
      body: productsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
        error: (error, _) => _PageMessage(
          text: 'Erro ao carregar produtos: $error',
          color: Colors.redAccent,
        ),
        data: (products) => customersAsync.when(
          loading: () => _buildContent(products, const [], const [], null, const []),
          error: (_, _) => _buildContent(products, const [], const [], null, const []),
          data: (customers) {
            final activeCustomers = customers.where((customer) => customer.isActive).toList();
            final initialCustomer = widget.initialCustomer;
            if (initialCustomer != null &&
                !activeCustomers.any((customer) => customer.id == initialCustomer.id)) {
              activeCustomers.add(initialCustomer);
            }
            return employeesAsync.when(
            loading: () => _buildContent(products, activeCustomers, const [], null, const []),
            error: (_, _) => _buildContent(products, activeCustomers, const [], null, const []),
            data: (employees) => companyAsync.when(
              loading: () => _buildContent(products, activeCustomers, employees, null, paymentMethodsAsync.valueOrNull ?? const []),
              error: (_, _) => _buildContent(products, activeCustomers, employees, null, paymentMethodsAsync.valueOrNull ?? const []),
              data: (company) => _buildContent(products, activeCustomers, employees, company, paymentMethodsAsync.valueOrNull ?? const []),
            ),
          );
          },
        ),
      ),
    );
  }

  Widget _buildContent(
    List<SaleProduct> products,
    List<CustomerEntity> customers,
    List<EmployeeEntity> employees,
    CompanyEntity? company,
    List<PaymentMethodEntity> paymentMethods,
  ) {
    final cart = ref.watch(saleCartProvider);
    final isLoading = ref.watch(completeSaleProvider).isLoading;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sectionTitle('Catálogo'),
                  ProductSearchField(
                    products: products,
                    onProductSelected: (product) =>
                        ref.read(saleCartProvider.notifier).addProduct(product),
                  ),
                  const SizedBox(height: 20),
                  _sectionTitle('Carrinho'),
                  SaleCart(
                    items: cart.items,
                    onIncrement: (id) =>
                        ref.read(saleCartProvider.notifier).increment(id),
                    onDecrement: (id) =>
                        ref.read(saleCartProvider.notifier).decrement(id),
                    onRemove: (id) =>
                        ref.read(saleCartProvider.notifier).remove(id),
                  ),
                  const SizedBox(height: 20),
                  _buildCustomerSelector(customers, cart.customerId),
                  const SizedBox(height: 12),
                  _buildEmployeeSelector(
                    employees,
                    _resolveEmployeeId(employees, cart.employeeId),
                  ),
                  const SizedBox(height: 12),
                  _buildInstallmentsField(),
                  const SizedBox(height: 12),
                  _buildDateTimeFields(),
                  const SizedBox(height: 12),
                  _buildDiscountField(),
                  const SizedBox(height: 12),
                  _buildEntryField(cart.totalCents),
                  const SizedBox(height: 12),
                  _buildEntryPaymentMethodSelector(paymentMethods),
                  const SizedBox(height: 20),
                  SaleTotalCard(
                    subtotalCents: cart.subtotalCents,
                    discountCents: cart.discountCents,
                    totalCents: cart.totalCents,
                    entryCents: _tryParseEntryCents(_entryController.text) ?? 0,
                  ),
                  const SizedBox(height: 16),
                  Focus(
                    canRequestFocus: false,
                    onFocusChange: (focused) {
                      if (!mounted || _registerButtonFocused == focused) return;
                      setState(() => _registerButtonFocused = focused);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _registerButtonFocused
                              ? const Color(0xFF6EE7B7)
                              : Colors.transparent,
                          width: 3,
                        ),
                        boxShadow: _registerButtonFocused
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF6EE7B7)
                                      .withValues(alpha: 0.32),
                                  blurRadius: 12,
                                  spreadRadius: 1,
                                ),
                              ]
                            : const [],
                      ),
                      child: FilledButton.icon(
                        onPressed: isLoading || cart.items.isEmpty
                            ? null
                            : () => _complete(
                                  customers,
                                  employees,
                                  company,
                                  paymentMethods,
                                ),
                        icon: isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline),
                        label: Text(
                          isLoading ? 'REGISTRANDO...' : 'REGISTRAR VENDA',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppMenuColors.sale,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey[800],
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomerSelector(
    List<CustomerEntity> customers,
    String? selectedCustomerId,
  ) {
    final Map<String, String> customerOptions = {
      for (final customer in customers) customer.id: customer.name,
    };

    return AppFormSelectField<String>(
      label: 'Cliente',
      value: customerOptions.containsKey(selectedCustomerId)
          ? selectedCustomerId
          : customerOptions.containsKey(widget.initialCustomer?.id)
              ? widget.initialCustomer!.id
              : null,
      options: customerOptions,
      sheetTitle: 'Selecione o Cliente',
      primaryColor: AppMenuColors.customer,
      readOnly: widget.lockAssignment,
      onChanged: (value) =>
          ref.read(saleCartProvider.notifier).setCustomerId(value),
      action: AppFormSelectAction(
        label: 'Novo Cliente',
        icon: Icons.person_add_outlined,
        backgroundColor: AppMenuColors.customer,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CustomerFormPage()),
          );
        },
      ),
    );
  }

  Widget _buildEmployeeSelector(List<EmployeeEntity> employees, String? selectedEmployeeId) {
    final activeEmployees = employees.where((employee) => employee.isActive).toList();
    final options = <String, String>{for (final employee in activeEmployees) employee.id: employee.name};
    return AppFormSelectField<String>(
      label: 'Vendedor', 
      value: selectedEmployeeId, 
      options: options,
      sheetTitle: 'Selecione o Funcionário', 
      primaryColor: AppMenuColors.employees,
      readOnly: !_canAssignEmployee,
      textInputAction: TextInputAction.next,
      onSubmitted: (_) => _focusNextField(),
      onChanged: (value) => ref.read(saleCartProvider.notifier).setEmployeeId(value),
      action: AppFormSelectAction(
        label: 'Novo Funcionário', 
        icon: Icons.badge_outlined, 
        backgroundColor: AppMenuColors.employees,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeFormPage())),
      ),
    );
  }

  String? _resolveEmployeeId(
    List<EmployeeEntity> employees,
    String? selectedEmployeeId,
  ) {
    if (_canAssignEmployee) return selectedEmployeeId;
    if (selectedEmployeeId != null &&
        employees.any((employee) => employee.id == selectedEmployeeId)) {
      return selectedEmployeeId;
    }
    final email = Supabase.instance.client.auth.currentUser?.email?.trim().toLowerCase();
    if (email == null || email.isEmpty) return null;
    for (final employee in employees) {
      if (employee.email?.trim().toLowerCase() == email) return employee.id;
    }
    return null;
  }

  Widget _buildInstallmentsField() {
    return TextFormField(
      controller: _installmentsController,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: const TextStyle(color: Colors.white),
      validator: (value) {
        final parsed = int.tryParse(value?.trim() ?? '');
        return parsed == null || parsed <= 0 ? 'Informe um número de parcelas maior que zero' : null;
      },
      decoration: InputDecoration(
        labelText: 'Parcelas',
        labelStyle: const TextStyle(color: Colors.white70),
        prefixIcon: const Icon(Icons.payments_outlined, color: Colors.white54),
        filled: true,
        fillColor: const Color(0xFF424242),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              focusedBorder: _focusBorder,
        errorStyle: const TextStyle(color: Colors.redAccent),
      ),
      onChanged: (value) {
        final parsed = int.tryParse(value.trim());
        if (parsed != null && parsed > 0) {
          ref.read(saleCartProvider.notifier).setInstallments(parsed);
        }
      },
    );
  }

  Widget _buildDateTimeFields() {
    final canEditSaleDateTime = AccessControl.current.isAdmin;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            enabled: canEditSaleDateTime,
            controller: _saleDateController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [_DateInputFormatter()],
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Data da venda',
              hintText: 'DD/MM/AAAA',
              prefixIcon: const Icon(Icons.calendar_today_outlined, color: Colors.white54),
              filled: true,
              fillColor: const Color(0xFF424242),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              focusedBorder: _focusBorder,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: TextField(
            enabled: canEditSaleDateTime,
            controller: _saleTimeController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [_TimeInputFormatter()],
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Hora',
              hintText: 'HH:MM',
              prefixIcon: const Icon(Icons.access_time, color: Colors.white54),
              filled: true,
              fillColor: const Color(0xFF424242),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              focusedBorder: _focusBorder,
            ),
          ),
        ),
      ],
    );
  }

  DateTime? _parseSaleDateTime() {
    final date = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(_saleDateController.text);
    final time = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(_saleTimeController.text);
    if (date == null || time == null) return null;
    final day = int.parse(date[1]!);
    final month = int.parse(date[2]!);
    final year = int.parse(date[3]!);
    final hour = int.parse(time[1]!);
    final minute = int.parse(time[2]!);
    if (hour > 23 || minute > 59) return null;
    final parsed = DateTime(year, month, day, hour, minute);
    if (parsed.year != year || parsed.month != month || parsed.day != day) return null;
    return parsed;
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatTime(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  Widget _buildDiscountField() {
    return TextField(
      controller: _discountController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
      ],
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: 'Desconto em Reais (R\$)',
        labelStyle: const TextStyle(color: Colors.white70),
        prefixIcon: const Icon(Icons.discount_outlined, color: Colors.white54),
        filled: true,
        fillColor: const Color(0xFF424242),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        focusedBorder: _focusBorder,
      ),
      onChanged: (value) {
        ref
            .read(saleCartProvider.notifier)
            .setDiscountCents(_parseDiscountCents(value));
      },
    );
  }

  Widget _buildEntryField(int totalCents) {
    final parsedEntryCents = _tryParseEntryCents(_entryController.text);
    final entryCents = parsedEntryCents ?? 0;
    return TextField(
      controller: _entryController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
      ],
      style: const TextStyle(color: Colors.white),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: 'Entrada (R\$)',
        helperText: 'Valor pago no ato; o saldo será dividido em parcelas.',
        errorText: parsedEntryCents == null
            ? 'Informe um valor de entrada válido.'
            : entryCents > totalCents
                ? 'A entrada não pode ser maior que o total da venda.'
                : null,
        labelStyle: const TextStyle(color: Colors.white70),
        helperStyle: const TextStyle(color: Colors.white54),
        prefixIcon: const Icon(Icons.payments_outlined, color: Colors.white54),
        filled: true,
        fillColor: const Color(0xFF424242),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        focusedBorder: _focusBorder,
      ),
    );
  }

  Widget _buildEntryPaymentMethodSelector(
    List<PaymentMethodEntity> paymentMethods,
  ) {
    final activeMethods =
        paymentMethods.where((method) => method.isActive).toList();
    final options = <String, String>{
      for (final method in activeMethods) method.id: method.name,
    };
    final selectedId = options.containsKey(_entryPaymentMethodId)
        ? _entryPaymentMethodId
        : null;
    return AppFormSelectField<String>(
      label: 'Forma de pagamento da entrada',
      value: selectedId,
      options: options,
      sheetTitle: 'Selecione a forma de pagamento da entrada',
      primaryColor: AppMenuColors.sale,
      onChanged: (value) => setState(() => _entryPaymentMethodId = value),
      action: AppFormSelectAction(
        label: 'Nova Forma de Pagamento',
        icon: Icons.account_balance_wallet_outlined,
        backgroundColor: AppMenuColors.sale,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PaymentMethodFormPage()),
        ),
      ),
    );
  }

  int _parseDiscountCents(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return 0;

    final normalized = raw.contains(',')
        ? raw.replaceAll('.', '').replaceAll(',', '.')
        : raw;

    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite || parsed < 0) return 0;

    return (parsed * 100).round();
  }

  int? _tryParseEntryCents(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return 0;

    final normalized = raw.contains(',')
        ? raw.replaceAll('.', '').replaceAll(',', '.')
        : raw;
    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite || parsed < 0) return null;
    return (parsed * 100).round();
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  CustomerEntity? _findCustomer(List<CustomerEntity> items, String? id) {
    for (final item in items) { if (item.id == id) return item; }
    return null;
  }

  EmployeeEntity? _findEmployee(List<EmployeeEntity> items, String? id) {
    for (final item in items) { if (item.id == id) return item; }
    return null;
  }

  void _complete(
    List<CustomerEntity> customers,
    List<EmployeeEntity> employees,
    CompanyEntity? company,
    List<PaymentMethodEntity> paymentMethods,
  ) {
    final saleDateTime = _parseSaleDateTime();
    if (saleDateTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe uma data e hora válidas (DD/MM/AAAA e HH:MM).')),
      );
      return;
    }
    final cart = ref.read(saleCartProvider);
    final installments = int.tryParse(_installmentsController.text.trim());
    if (installments == null || installments <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe a quantidade de parcelas.')));
      return;
    }
    final parsedEntryCents = _tryParseEntryCents(_entryController.text);
    if (parsedEntryCents == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um valor de entrada válido.')),
      );
      return;
    }
    final entryCents = parsedEntryCents;
    if (entryCents > cart.totalCents) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A entrada não pode ser maior que o total da venda.')),
      );
      return;
    }
    final activePaymentMethodIds = paymentMethods
        .where((method) => method.isActive)
        .map((method) => method.id)
        .toSet();
    final employeeId = _resolveEmployeeId(employees, cart.employeeId);
    final hasActiveSeller = employees.any(
      (employee) => employee.id == employeeId && employee.isActive,
    );
    if (entryCents > 0 && !hasActiveSeller) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione o vendedor para registrar quem recebeu a entrada.'),
        ),
      );
      return;
    }
    if (entryCents > 0 &&
        (_entryPaymentMethodId == null ||
            !activePaymentMethodIds.contains(_entryPaymentMethodId))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione a forma de pagamento da entrada.'),
        ),
      );
      return;
    }
    final selectedCustomerId = cart.customerId ?? widget.initialCustomer?.id;
    final customerId = customers.any((customer) => customer.id == selectedCustomerId)
        ? selectedCustomerId
        : widget.initialCustomer?.id;
    final draft = SaleDraft(
      id: const Uuid().v4(),
      customerId: customerId,
      employeeId: employeeId,
      installments: installments,
      discountCents: cart.discountCents,
      entryCents: entryCents,
      entryPaymentMethodId:
          entryCents > 0 ? _entryPaymentMethodId : null,
      soldAt: saleDateTime.toUtc(),
      items: cart.items,
    );
    _pendingDraft = draft;
    _pendingCustomer = _findCustomer(customers, draft.customerId);
    _pendingEmployee = _findEmployee(employees, draft.employeeId);
    _pendingCompany = company;
    ref.read(completeSaleProvider.notifier).complete(draft);
  }
}

class _PageMessage extends StatelessWidget {
  final String text;
  final Color color;

  const _PageMessage({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Center(child: Text(text, style: TextStyle(color: color)));
  }
}

class _DateInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length && i < 8; i++) {
      if (i == 2 || i == 4) buffer.write('/');
      buffer.write(digits[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

class _TimeInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 4 ? digits.substring(0, 4) : digits;
    final text = limited.length > 2
        ? '${limited.substring(0, 2)}:${limited.substring(2)}'
        : limited;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
