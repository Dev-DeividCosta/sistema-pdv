import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/auth/access_control.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../domain/entities/customer.dart';
import '../../../sale/domain/entities/sale.dart';
import '../../../sale/domain/entities/sale_status.dart';
import '../../../../core/widgets/sale_status_tag.dart';
import '../../../sale/presentation/pages/sale_detail_page.dart';
import '../../../sale/presentation/providers/sale_provider.dart';
import '../../../auth/presentation/access_blocked_screen.dart';

class CustomerPurchaseHistoryPage extends ConsumerStatefulWidget {
  final CustomerEntity customer;

  const CustomerPurchaseHistoryPage({super.key, required this.customer});

  @override
  ConsumerState<CustomerPurchaseHistoryPage> createState() =>
      _CustomerPurchaseHistoryPageState();
}

class _CustomerPurchaseHistoryPageState
    extends ConsumerState<CustomerPurchaseHistoryPage> {
  final _searchController = TextEditingController();
  String _query = '';
  String _status = SaleStatus.pending.value;
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AccessControl.has(AppPermissions.viewPurchaseList)) {
      return const AccessBlockedScreen();
    }
    final salesAsync = ref.watch(saleHistoryStreamProvider);

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF171717),
      appBar: const AppAppBar(
        title: 'Lista de compras',
        backgroundColor: AppMenuColors.customer,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: salesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
        error: (error, _) => _message(
          'Erro ao carregar as compras: $error',
          Colors.redAccent,
        ),
        data: _buildContent,
      ),
    );
  }

  Widget _buildContent(List<SaleEntity> sales) {
    final customerSales = sales
        .where((sale) => sale.customerId == widget.customer.id)
        .toList(growable: false);
    final filtered = customerSales.where(_matches).toList(growable: false);
    final totalPurchased = customerSales
        .where((sale) => sale.saleStatus == SaleStatus.paid)
        .fold<int>(0, (sum, sale) => sum + sale.totalCents);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _summaryCard(customerSales, totalPurchased),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Buscar por produto, compra ou pagamento',
                  hintStyle: TextStyle(color: Colors.grey[500]),
                  prefixIcon: const Icon(Icons.search, color: Colors.white70),
                  filled: true,
                  fillColor: const Color(0xFF262626),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _statusFilter()),
                  const SizedBox(width: 8),
                  Expanded(child: _dateFilter()),
                ],
              ),
              const SizedBox(height: 18),
              if (filtered.isEmpty)
                _message(
                  customerSales.isEmpty
                      ? 'Nenhuma compra registrada para este cliente.'
                      : 'Nenhuma compra corresponde aos filtros.',
                  Colors.grey,
                )
              else
                for (final sale in filtered) _purchaseCard(sale),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(List<SaleEntity> sales, int totalPurchased) {
    final completedCount = sales.where((sale) => sale.saleStatus == SaleStatus.paid).length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppMenuColors.customer.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppMenuColors.customer.withValues(alpha: 0.65),
        ),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 24,
            backgroundColor: AppMenuColors.customer,
            child: Icon(Icons.shopping_bag_outlined, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.customer.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '$completedCount ${completedCount == 1 ? 'compra concluída' : 'compras concluídas'}',
                  style: TextStyle(color: Colors.grey[300]),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _money(totalPurchased),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusFilter() {
    return DropdownButtonFormField<String>(
      initialValue: _status,
      onChanged: (value) => setState(() => _status = value ?? 'all'),
      dropdownColor: const Color(0xFF262626),
      style: const TextStyle(color: Colors.white),
      decoration: _filterDecoration('Status'),
      items: [
        const DropdownMenuItem(value: 'all', child: Text('Todos os status')),
        for (final status in SaleStatus.values)
          DropdownMenuItem(value: status.value, child: Text(status.label)),
      ],
    );
  }

  Widget _dateFilter() {
    return OutlinedButton.icon(
      onPressed: _chooseDateRange,
      icon: const Icon(Icons.date_range, color: Colors.white70),
      label: Text(
        _dateRange == null
            ? 'Qualquer período'
            : '${_formatDate(_dateRange!.start)} – ${_formatDate(_dateRange!.end)}',
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white70),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        side: const BorderSide(color: Colors.white24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _purchaseCard(SaleEntity sale) {
    final productNames = sale.items.map((item) => item.productName).take(2).join(', ');
    final extraCount = sale.items.length > 2 ? ' e mais ${sale.items.length - 2}' : '';
    final itemsSummary = productNames.isEmpty
        ? 'Nenhum item informado'
        : '$productNames$extraCount';
    final status = sale.saleStatus;
    final statusColor = status.color;

    return Card(
      color: statusColor.withValues(alpha: 0.10),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: statusColor.withValues(alpha: 0.55),
          width: 1,
        ),
      ),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SaleDetailPage(saleId: sale.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppMenuColors.sale.withValues(alpha: 0.15),
                          child: const Icon(Icons.person, color: AppMenuColors.sale, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Compra #${_shortId(sale.id)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _money(sale.totalCents),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _infoChip(
                      Icons.calendar_today,
                      _formatDateTime(sale.soldAt),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _infoChip(
                      Icons.payment,
                      sale.paymentMethod ?? 'N/A',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _infoChip(
                      Icons.format_list_numbered,
                      '${sale.installments}x',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _infoChip(Icons.shopping_bag_outlined, itemsSummary),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: Colors.white12, height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '#${_shortId(sale.id)}',
                    style: TextStyle(color: Colors.grey[500], fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  SaleStatusTag(status: sale.status, compact: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey[400]),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(color: Colors.grey[300], fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  bool _matches(SaleEntity sale) {
    if (_status != 'all' && sale.status != _status) return false;

    if (_dateRange != null) {
      final day = DateTime(sale.soldAt.year, sale.soldAt.month, sale.soldAt.day);
      final start = DateTime(
        _dateRange!.start.year,
        _dateRange!.start.month,
        _dateRange!.start.day,
      );
      final end = DateTime(
        _dateRange!.end.year,
        _dateRange!.end.month,
        _dateRange!.end.day,
      );
      if (day.isBefore(start) || day.isAfter(end)) return false;
    }

    final status = sale.saleStatus;
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;

    return sale.id.toLowerCase().contains(query) ||
        status.label.toLowerCase().contains(query) || sale.status.toLowerCase().contains(query) ||
        (sale.paymentMethod ?? '').toLowerCase().contains(query) ||
        sale.items.any((item) => item.productName.toLowerCase().contains(query));
  }

  Future<void> _chooseDateRange() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _dateRange,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(primary: AppMenuColors.customer),
        ),
        child: child!,
      ),
    );
    if (selected != null && mounted) setState(() => _dateRange = selected);
  }

  InputDecoration _filterDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white70),
      filled: true,
      fillColor: const Color(0xFF262626),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget _message(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Center(child: Text(text, style: TextStyle(color: color))),
    );
  }

  String _money(int cents) =>
      'R\$ ${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')}';

  String _shortId(String id) => id.length > 8 ? id.substring(0, 8) : id;

  String _formatDateTime(DateTime date) {
    final local = date.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}';
  }
}
