import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/auth/access_control.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../../../core/widgets/forms/app_form_select_field.dart';
import '../../../company/domain/entities/company.dart';
import '../../../company/presentation/providers/company_provider.dart';
import '../../../customer/domain/entities/customer.dart';
import '../../../customer/presentation/providers/customer_form_provider.dart';
import '../../../employee/domain/entities/employee.dart';
import '../../../employee/presentation/providers/employee_provider.dart';
import '../../../payment/domain/entities/payment.dart';
import '../../../payment/presentation/pages/payment_page.dart';
import '../../../payment/presentation/providers/payment_provider.dart';
import '../../../payment/presentation/utils/receipt_pdf_builder.dart';
import '../../domain/entities/sale.dart';
import '../../domain/entities/sale_status.dart';
import '../providers/sale_provider.dart';
import '../../../auth/presentation/access_blocked_screen.dart';

class SaleDetailPage extends ConsumerWidget {
  final String saleId;

  const SaleDetailPage({super.key, required this.saleId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!AccessControl.has(AppPermissions.viewSaleDetail)) {
      return const AccessBlockedScreen();
    }
    ref.listen(updateSaleStatusProvider, (previous, next) {
      next.whenOrNull(
        error: (error, _) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Não foi possível atualizar o status: $error'),
              backgroundColor: Colors.red,
            ),
          );
        },
      );
    });
    final saleAsync = ref.watch(saleByIdProvider(saleId));
    final customersAsync = ref.watch(customersStreamProvider);
    final companyAsync = ref.watch(companyProvider);

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF171717),
      appBar: const AppAppBar(
        title: 'Detalhe da Venda',
        backgroundColor: AppMenuColors.sale,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: saleAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: Colors.white)),
        error: (error, _) => Center(
          child: Text('Erro ao carregar a venda: $error', style: const TextStyle(color: Colors.redAccent)),
        ),
        data: (sale) => _buildContent(
          context,
          ref,
          sale,
          customersAsync.whenOrNull(data: (customers) => customers),
          companyAsync.whenOrNull(data: (company) => company),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    SaleEntity sale,
  ) async {
    if (!AccessControl.current.isAdmin) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir venda?'),
        content: Text(
          sale.status == SaleStatus.returned.value
              ? 'A venda será removida do histórico e dos relatórios. Os itens '
                  'já foram devolvidos ao estoque. Pagamentos já registrados '
                  'não serão estornados. Deseja continuar?'
              : 'A venda será removida do histórico e dos relatórios, e os itens '
                  'serão devolvidos ao estoque. Pagamentos já registrados não '
                  'serão estornados. Deseja continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('CANCELAR'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('EXCLUIR VENDA'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(deleteSaleProvider.notifier).deleteSale(sale.id);
      if (!context.mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível excluir a venda: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    SaleEntity sale,
    List<CustomerEntity>? customers,
    CompanyEntity? company,
  ) {
    final customer = sale.customerId == null
        ? null
        : customers?.where((item) => item.id == sale.customerId).firstOrNull;
    final customerName = customer?.name;
    final paymentsAsync = ref.watch(salePaymentsStreamProvider(sale.id));
    final payments = paymentsAsync.whenOrNull(data: (payments) => payments) ?? const [];
    final employeesAsync = ref.watch(employeesStreamProvider);
    final employees = employeesAsync.whenOrNull(data: (items) => items) ?? const [];
    final employeeName = sale.employeeId == null
        ? null
        : employees
            .where((employee) => employee.id == sale.employeeId)
            .map((employee) => employee.name)
            .firstOrNull;
    final employee = sale.employeeId == null
        ? null
        : employees.where((item) => item.id == sale.employeeId).firstOrNull;

    final paid = payments.where((payment) => payment.isCompleted).fold<int>(0, (sum, payment) => sum + payment.amountCents);
    final remaining = sale.totalCents - paid;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _headerCard(context, ref, sale, customer, employee, company, customerName, employeeName),
              const SizedBox(height: 16),
              const Text(
                'Itens da venda',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              _itemsCard(sale.items),
              const SizedBox(height: 16),
              _remainingCard(remaining),
              const SizedBox(height: 20),
              _paymentsSection(
                context,
                sale,
                payments,
                employees,
                remaining,
                customer,
                company,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerCard(
    BuildContext context,
    WidgetRef ref,
    SaleEntity sale,
    CustomerEntity? customer,
    EmployeeEntity? employee,
    CompanyEntity? company,
    String? customerName,
    String? employeeName,
  ) {
    final isAdmin = AccessControl.current.isAdmin;
    final isDeletingSale = ref.watch(deleteSaleProvider).isLoading;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFF262626), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: AppMenuColors.sale,
                child: Icon(Icons.receipt_long, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Código da venda',
                      style: TextStyle(color: Colors.grey[400], fontSize: 12),
                    ),
                    Text(
                      _shortId(sale.id),
                      style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              if (isAdmin) OutlinedButton.icon(
                onPressed: isDeletingSale
                    ? null
                    : () => _confirmDelete(context, ref, sale),
                icon: Icon(
                  isDeletingSale ? Icons.hourglass_top : Icons.delete_outline,
                  size: 17,
                ),
                label: Text(isDeletingSale ? 'Aguarde' : 'Excluir venda'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  disabledForegroundColor: Colors.white54,
                  side: BorderSide(
                    color: isDeletingSale ? Colors.white24 : Colors.redAccent,
                  ),
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (isAdmin) const SizedBox(width: 4),
              IconButton(
                tooltip: 'Compartilhar comprovante da compra',
                onPressed: () => _shareSale(context, sale, customer, employee, company),
                icon: const Icon(Icons.share_outlined, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppFormSelectField<String>(
            label: 'Status da venda',
            value: sale.status,
            options: {
              for (final status in SaleStatus.values) status.value: status.label,
            },
            optionColorBuilder: (value) => value.saleStatus.color,
            sheetTitle: 'Alterar status da venda',
            primaryColor: AppMenuColors.sale,
            readOnly: !isAdmin || sale.status == SaleStatus.returned.value,
            disabledOptions: const {},
            onChanged: (value) {
              if (!AccessControl.current.isAdmin ||
                  value == null ||
                  value == sale.status) {
                return;
              }
              ref.read(updateSaleStatusProvider.notifier).changeStatus(sale.id, value);
            },
          ),
          const SizedBox(height: 20),
          _metadata('Data da venda', _formatDateTime(sale.soldAt)),
          _metadata('Cliente', customerName ?? (sale.customerId == null ? 'Não informado' : 'Cliente vinculado')),
          if (sale.customerId != null && customerName == null)
            _metadata('ID do cliente', sale.customerId!),
          _metadata('Vendedor', employeeName ?? (sale.employeeId == null ? 'Não informado' : 'Vendedor vinculado')),
          _metadata(
            'Entrada',
            sale.entryCents > 0 ? _money(sale.entryCents) : 'Nenhuma',
          ),
          _metadata(
            'Parcelas',
            sale.entryCents > 0 && sale.entryCents >= sale.totalCents
                ? 'Sem saldo parcelado'
                : _getInstallmentsText(
                    sale.totalCents - sale.entryCents,
                    sale.installments,
                  ),
          ),
          const SizedBox(height: 8),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 8),
          _metadata('Subtotal', _money(sale.subtotalCents)),
          _metadata('Desconto', sale.discountCents > 0 ? _money(sale.discountCents) : 'Nenhum'),
          _metadata('Total', _money(sale.totalCents)),
        ],
      ),
    );
  }

  Widget _itemsCard(List<SaleItem> items) {
    return Container(
      decoration: BoxDecoration(color: const Color(0xFF262626), borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(items[index].productName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text('${items[index].quantity} x ${_money(items[index].unitPriceCents)}', style: TextStyle(color: Colors.grey[400])),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(_money(items[index].totalCents), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            if (index != items.length - 1) const Divider(color: Colors.white12, height: 1),
          ],
        ],
      ),
    );
  }

  Widget _remainingCard(int remaining) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFF1F6F5B), borderRadius: BorderRadius.circular(16)),
      child: _totalLine('FALTA PAGAR', remaining > 0 ? remaining : 0, emphasized: true),
    );
  }

  Widget _paymentsSection(
    BuildContext context,
    SaleEntity sale,
    List<PaymentEntity> payments,
    List<EmployeeEntity> employees,
    int remaining,
    CustomerEntity? customer,
    CompanyEntity? company,
  ) {
    final isReturned = sale.status == SaleStatus.returned.value;
    final remainingAfter = <String, int>{};
    var running = sale.totalCents;
    for (final payment in payments.reversed) {
      if (payment.isCompleted) running -= payment.amountCents;
      remainingAfter[payment.id] = running;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: remaining > 0 && !isReturned
              ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaymentPage(saleId: sale.id)))
              : null,
          icon: const Icon(Icons.add_card),
          label: Text(
            isReturned
                ? 'VENDA DEVOLVIDA'
                : remaining > 0
                    ? 'EFETUAR PAGAMENTO'
                    : 'VENDA QUITADA',
          ),
          style: FilledButton.styleFrom(backgroundColor: AppMenuColors.sale, disabledBackgroundColor: Colors.grey[800]),
        ),
        const SizedBox(height: 24),
        const Text('Histórico de pagamentos', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (payments.isEmpty)
          _paymentMessage('Nenhum pagamento registrado.')
        else
          Container(
            decoration: BoxDecoration(color: const Color(0xFF262626), borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                for (var index = 0; index < payments.length; index++) ...[
                  _paymentTile(
                    context,
                    sale,
                    payments[index],
                    employees,
                    remainingAfter[payments[index].id] ?? remaining,
                    customer,
                    company,
                  ),
                  if (index != payments.length - 1) const Divider(color: Colors.white12, height: 1),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _paymentTile(
    BuildContext context,
    SaleEntity sale,
    PaymentEntity payment,
    List<EmployeeEntity> employees,
    int remainingAfter,
    CustomerEntity? customer,
    CompanyEntity? company,
  ) {
    final seller = sale.employeeId == null
        ? null
        : employees.where((item) => item.id == sale.employeeId).firstOrNull;
    final collector = payment.employeeId == null
        ? null
        : employees.where((item) => item.id == payment.employeeId).firstOrNull;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppMenuColors.sale.withValues(alpha: 0.18),
                child: const Icon(Icons.payments_outlined, color: AppMenuColors.sale),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _money(payment.amountCents),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                    if (payment.isDownPayment) ...[
                      const SizedBox(height: 3),
                      const Text(
                        'Entrada recebida na venda',
                        style: TextStyle(color: Color(0xFF86C5A6), fontSize: 12),
                      ),
                      const SizedBox(height: 5),
                    ] else
                      const SizedBox(height: 6),
                    _paymentStatusTag(payment.paymentStatus),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Compartilhar comprovante do pagamento',
                onPressed: () => _sharePayment(
                  context,
                  sale,
                  payment,
                  seller,
                  collector,
                  customer,
                  company,
                  sale.totalCents - remainingAfter,
                ),
                icon: const Icon(Icons.share_outlined, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _paymentDetailText('Data', _formatDateTime(payment.paidAt)),
                _paymentDetailText('Forma', payment.paymentMethodName ?? 'Não informada'),
                _paymentDetailText('Cobrado por', collector?.name ?? 'Não informado'),
                const SizedBox(height: 6),
                const Divider(color: Colors.white12, height: 1),
                const SizedBox(height: 8),
                _paymentDetailText('Saldo devedor', _money(remainingAfter), isHighlighted: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentDetailText(String label, String value, {bool isHighlighted = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                color: isHighlighted ? Colors.white : Colors.grey[300],
                fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareSale(
    BuildContext context,
    SaleEntity sale,
    CustomerEntity? customer,
    EmployeeEntity? employee,
    CompanyEntity? company,
  ) async {
    try {
      final bytes = await ReceiptPdfBuilder.buildSaleReceipt(
        sale: sale,
        customer: customer,
        employee: employee,
        company: company,
      );
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/Comprovante_de_compra_${sale.id}.pdf');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        text: 'Comprovante de compra — venda ${sale.id}',
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível compartilhar o comprovante: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _sharePayment(
    BuildContext context,
    SaleEntity sale,
    PaymentEntity payment,
    EmployeeEntity? seller,
    EmployeeEntity? collector,
    CustomerEntity? customer,
    CompanyEntity? company,
    int totalPaidAfterPayment,
  ) async {
    try {
      final bytes = await ReceiptPdfBuilder.buildPaymentReceipt(
        sale: sale,
        payment: payment,
        seller: seller,
        collector: collector,
        customer: customer,
        company: company,
        totalPaidAfterPayment: totalPaidAfterPayment,
      );
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/Comprovante_de_pagamento_${payment.id}.pdf');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        text: 'Comprovante de pagamento — venda ${sale.id}',
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível compartilhar o comprovante: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _paymentStatusTag(String status) {
    final isCompleted = status == PaymentStatus.completed;
    final color = isCompleted ? const Color(0xFF86C5A6) : Colors.orangeAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
      child: Text(paymentStatusLabel(status), style: TextStyle(color: color, fontSize: 11)),
    );
  }

  Widget _paymentMessage(String text) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: const Color(0xFF262626), borderRadius: BorderRadius.circular(16)),
        child: Text(text, style: TextStyle(color: Colors.grey[400])),
      );

  Widget _totalLine(String label, int cents, {bool emphasized = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: Colors.white, fontWeight: emphasized ? FontWeight.w800 : FontWeight.normal, fontSize: emphasized ? 18 : 14),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _money(cents),
          style: TextStyle(color: Colors.white, fontWeight: emphasized ? FontWeight.w800 : FontWeight.normal, fontSize: emphasized ? 22 : 14),
        ),
      ],
    );
  }

  Widget _metadata(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: TextStyle(color: Colors.grey[500])),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(value, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  String _getInstallmentsText(int totalCents, int installments) {
    if (installments <= 0) return '-';
    if (installments == 1) return '1 de ${_money(totalCents)}';

    final baseValue = totalCents ~/ installments;
    final remainder = totalCents % installments;

    if (remainder == 0) {
      return '$installments de ${_money(baseValue)}';
    }

    final lastValue = baseValue + remainder;
    return '$installments de ${_money(baseValue)}, sendo 1 de ${_money(lastValue)}';
  }

  String _shortId(String id) => id.length <= 8 ? id : id.substring(id.length - 8);

  String _formatDateTime(DateTime value) => '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} às ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  String _money(int cents) {
    final signal = cents < 0 ? '-' : '';
    return '${signal}R\$ ${(cents.abs() / 100).toStringAsFixed(2).replaceAll('.', ',')}';
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
