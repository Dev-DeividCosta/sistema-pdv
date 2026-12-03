import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/list/app_group_card.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../providers/financial_provider.dart';
import 'financial_company_city_summary_page.dart';
import 'financial_company_period_page.dart';

class FinancialCompanyMonthsPage extends ConsumerStatefulWidget {
  const FinancialCompanyMonthsPage({super.key});

  @override
  ConsumerState<FinancialCompanyMonthsPage> createState() =>
      _FinancialCompanyMonthsPageState();
}

class _FinancialCompanyMonthsPageState
    extends ConsumerState<FinancialCompanyMonthsPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final monthsAsync = ref.watch(financialSaleMonthsProvider);

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF171717),
      appBar: AppAppBar(
        title: 'Financeiro da Empresa',
        backgroundColor: AppMenuColors.company,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 8,
                    bottom: 120,
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(
                          () => _searchQuery = value.trim().toLowerCase(),
                        ),
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Buscar por mês ou ano...',
                          hintStyle: TextStyle(color: Colors.grey[500]),
                          prefixIcon: const Icon(Icons.search, color: Colors.grey),
                          filled: true,
                          fillColor: const Color(0xFF262626),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Material(
                        color: const Color(0xFF323232),
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openPeriodSelector(
                            monthsAsync.valueOrNull ?? const <DateTime>[],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 16,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.date_range_outlined,
                                  color: AppMenuColors.company,
                                  size: 21,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Selecione o período',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Consulte por intervalo de datas',
                                        style: TextStyle(
                                          color: Colors.grey[400],
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      monthsAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.only(top: 32),
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                        error: (error, _) => _Message(
                          text: 'Erro ao carregar os meses das vendas.',
                          action: TextButton(
                            onPressed: () =>
                                ref.invalidate(financialSaleMonthsProvider),
                            child: const Text('Tentar novamente'),
                          ),
                        ),
                        data: _buildMonthGroups,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthGroups(List<DateTime> months) {
    final filteredMonths = months.where((month) {
      final label = _monthLabel(month).toLowerCase();
      return label.contains(_searchQuery) ||
          month.year.toString().contains(_searchQuery);
    }).toList()
      ..sort((a, b) => b.compareTo(a));

    if (filteredMonths.isEmpty) {
      return _Message(
        text: _searchQuery.isEmpty
            ? 'Nenhuma venda encontrada para exibir.'
            : 'Nenhum mês encontrado para "$_searchQuery".',
      );
    }

    final groupedMonths = <int, List<DateTime>>{};
    for (final month in filteredMonths) {
      groupedMonths.putIfAbsent(month.year, () => []).add(month);
    }
    final years = groupedMonths.keys.toList()..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final year in years)
          AppGroupCard<DateTime>(
            title: '$year',
            items: groupedMonths[year]!..sort((a, b) => b.compareTo(a)),
            itemBuilder: (context, month, index, totalItems) => InkWell(
              onTap: () => _openMonthReport(context, month),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: index < totalItems - 1
                        ? BorderSide(
                            color: Colors.grey.withValues(alpha: 0.1),
                          )
                        : BorderSide.none,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _monthLabel(month),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Relatório mensal da empresa',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.grey),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }


  Future<void> _openPeriodSelector(
    List<DateTime> availableMonths,
  ) async {
    final selectedRange = await Navigator.of(context).push<DateTimeRange>(
      MaterialPageRoute<DateTimeRange>(
        builder: (_) => FinancialCompanyPeriodPage(
          availableMonths: availableMonths,
        ),
      ),
    );
    if (!mounted || selectedRange == null) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FinancialCompanyCitySummaryPage(
          startDate: selectedRange.start,
          endDate: selectedRange.end,
        ),
      ),
    );
  }

  void _openMonthReport(BuildContext context, DateTime month) {
    final start = DateTime(month.year, month.month);
    final end = DateTime(month.year, month.month + 1, 0);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FinancialCompanyCitySummaryPage(
          startDate: start,
          endDate: end,
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  final Widget? action;

  const _Message({required this.text, this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 32),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, style: const TextStyle(color: Colors.grey)),
              ?action,
            ],
          ),
        ),
      );
}

String _monthLabel(DateTime date) {
  const months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];
  final month = months[date.month - 1];
  return '${month[0].toUpperCase()}${month.substring(1)} de ${date.year}';
}
