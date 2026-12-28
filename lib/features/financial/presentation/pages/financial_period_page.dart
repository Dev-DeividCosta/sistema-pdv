import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/app_menu_item.dart';
import '../../../../core/widgets/menu/base_menu_page.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../../customer/presentation/pages/customer_pending_page.dart';
import 'financial_company_months_page.dart';
import 'financial_employee_report_page.dart';

class FinancialPeriodPage extends StatelessWidget {
  const FinancialPeriodPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      AppMenuItem(
        title: 'Funcionários',
        icon: Icons.people_alt_outlined,
        color: AppMenuColors.company,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const FinancialEmployeeReportPage(),
          ),
        ),
      ),
      AppMenuItem(
        title: 'Empresa',
        icon: Icons.business_outlined,
        color: AppMenuColors.company,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const FinancialCompanyMonthsPage(),
          ),
        ),
      ),
      AppMenuItem(
        title: 'Distribuição por forma de pagamento',
        icon: Icons.pie_chart_outline,
        color: AppMenuColors.company,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const FinancialPaymentMethodDistributionPage(),
          ),
        ),
      ),
      AppMenuItem(
        title: 'Acompanhamento de pendências',
        icon: Icons.track_changes_rounded,
        color: AppMenuColors.company,
        onTap: () => AccessControl.pushIfAllowed(
          context,
          AppPermissions.viewPendingCustomers,
          (_) => const CustomerPendingPage(),
        ),
      ),
    ];

    return BaseMenuPage(
      title: 'Controle Financeiro',
      appBarColor: AppMenuColors.company,
      items: items,
    );
  }
}

class FinancialPaymentMethodDistributionPage extends ConsumerStatefulWidget {
  const FinancialPaymentMethodDistributionPage({super.key});

  @override
  ConsumerState<FinancialPaymentMethodDistributionPage> createState() =>
      _FinancialPaymentMethodDistributionPageState();
}

class _FinancialPaymentMethodDistributionPageState
    extends ConsumerState<FinancialPaymentMethodDistributionPage> {
  late Future<List<_PaymentMethodDistribution>> _distributionFuture;

  @override
  void initState() {
    super.initState();
    _distributionFuture = _loadDistribution();
  }

  Future<List<_PaymentMethodDistribution>> _loadDistribution() async {
    final db = ref.read(appDatabaseProvider);
    await db.ensureSalesTables();
    await db.ensurePaymentTables();
    final rows = await db.customSelect('''
      SELECT COALESCE(NULLIF(TRIM(pm.name), ''), 'Não informado') AS method_name,
             COALESCE(SUM(p.amount_cents), 0) AS total_cents,
             COUNT(*) AS payment_count
      FROM sale_payments p
      JOIN sales s ON s.id = p.sale_id AND s.is_deleted = 0
      LEFT JOIN payment_methods pm ON pm.id = p.payment_method_id
      WHERE p.payment_status = 'completed'
      GROUP BY lower(COALESCE(NULLIF(TRIM(pm.name), ''), 'Não informado'))
      ORDER BY total_cents DESC, method_name COLLATE NOCASE
    ''').get();

    return rows
        .map(
          (row) => _PaymentMethodDistribution(
            name: row.read<String>('method_name'),
            totalCents: row.read<int>('total_cents'),
            paymentCount: row.read<int>('payment_count'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> _refresh() async {
    final future = _loadDistribution();
    setState(() => _distributionFuture = future);
    try {
      await future;
    } catch (_) {
      // O estado de erro é apresentado pelo FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF171717),
      appBar: AppAppBar(
        title: 'Formas de pagamento',
        backgroundColor: AppMenuColors.company,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: RefreshIndicator.adaptive(
        onRefresh: _refresh,
        child: FutureBuilder<List<_PaymentMethodDistribution>>(
          future: _distributionFuture,
          builder: (context, snapshot) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 130),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: _buildContent(snapshot),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(AsyncSnapshot<List<_PaymentMethodDistribution>> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    if (snapshot.hasError) {
      return Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 36),
            const SizedBox(height: 12),
            const Text(
              'Não foi possível carregar a distribuição.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
            TextButton(
              onPressed: () => setState(() => _distributionFuture = _loadDistribution()),
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }

    final distributions = snapshot.data ?? const <_PaymentMethodDistribution>[];
    final grandTotal = distributions.fold<int>(
      0,
      (total, method) => total + method.totalCents,
    );
    if (distributions.isEmpty || grandTotal <= 0) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(
          child: Text(
            'Nenhum recebimento confirmado encontrado.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF262626),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppMenuColors.company.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total recebido',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 6),
              Text(
                _formatCurrency(grandTotal),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Histórico completo • ${distributions.length} formas de pagamento',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        for (var index = 0; index < distributions.length; index++)
          _PaymentMethodDistributionCard(
            distribution: distributions[index],
            grandTotalCents: grandTotal,
            color: _distributionColors[index % _distributionColors.length],
          ),
      ],
    );
  }

  String _formatCurrency(int cents) {
    final absoluteCents = cents.abs();
    final whole = (absoluteCents ~/ 100).toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    final decimal = (absoluteCents % 100).toString().padLeft(2, '0');
    return '${cents < 0 ? '-' : ''}R\$ $whole,$decimal';
  }
}

class _PaymentMethodDistribution {
  final String name;
  final int totalCents;
  final int paymentCount;

  const _PaymentMethodDistribution({
    required this.name,
    required this.totalCents,
    required this.paymentCount,
  });
}

const _distributionColors = <Color>[
  Color(0xFF4DB6AC),
  Color(0xFF64B5F6),
  Color(0xFFFFB74D),
  Color(0xFFBA68C8),
  Color(0xFFE57373),
  Color(0xFFAED581),
];

class _PaymentMethodDistributionCard extends StatelessWidget {
  final _PaymentMethodDistribution distribution;
  final int grandTotalCents;
  final Color color;

  const _PaymentMethodDistributionCard({
    required this.distribution,
    required this.grandTotalCents,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final share = grandTotalCents <= 0
        ? 0.0
        : (distribution.totalCents / grandTotalCents).clamp(0.0, 1.0).toDouble();
    final percentage = (share * 100).toStringAsFixed(1).replaceAll('.', ',');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF262626),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  distribution.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$percentage%',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 7,
              color: color,
              backgroundColor: Colors.white12,
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Text(
                  _formatCurrency(distribution.totalCents),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
              Text(
                '${distribution.paymentCount} ${distribution.paymentCount == 1 ? 'pagamento' : 'pagamentos'}',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatCurrency(int cents) {
    final absoluteCents = cents.abs();
    final whole = (absoluteCents ~/ 100).toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    final decimal = (absoluteCents % 100).toString().padLeft(2, '0');
    return '${cents < 0 ? '-' : ''}R\$ $whole,$decimal';
  }
}
