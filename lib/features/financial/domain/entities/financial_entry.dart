class FinancialEntry {
  final String saleId;
  final String? employeeId;
  final int amountCents;
  final int paidCents;
  final int pendingCents;
  final DateTime soldAt;
  final String city;
  final String saleStatus;
  final String customerName;
  final String? paymentMethod;
  final int installments;
  final String itemsSummary;
  final int itemCount;

  const FinancialEntry({
    this.saleId = '',
    this.employeeId,
    required this.amountCents,
    this.paidCents = 0,
    this.pendingCents = 0,
    required this.soldAt,
    required this.city,
    required this.saleStatus,
    this.customerName = 'Cliente Não informado',
    this.paymentMethod,
    this.installments = 1,
    this.itemsSummary = '',
    this.itemCount = 0,
  });
}

class FinancialGroup {
  final String label;
  final int amountCents;
  final int paidCents;
  final int pendingCents;
  final int saleCount;
  final Map<String, int> statusCounts;
  final List<FinancialEntry> sales;
  final List<FinancialCollection> collections;

  const FinancialGroup({
    required this.label,
    required this.amountCents,
    required this.paidCents,
    required this.pendingCents,
    required this.saleCount,
    required this.statusCounts,
    this.sales = const [],
    this.collections = const [],
  });
}

class FinancialCollection {
  final String paymentId;
  final String saleId;
  final int amountCents;
  final DateTime paidAt;
  final String customerName;
  final String collectorName;
  final String itemsSummary;
  final String? paymentMethod;

  const FinancialCollection({
    required this.paymentId,
    required this.saleId,
    required this.amountCents,
    required this.paidAt,
    required this.customerName,
    this.collectorName = 'Cobrador não informado',
    required this.itemsSummary,
    this.paymentMethod,
  });
}

class FinancialReport {
  final int totalCents;
  final int paidCents;
  final int pendingCents;
  final List<FinancialGroup> groups;
  final int saleCount;
  final Map<String, FinancialStatusTotal> statusTotals;
  final int netTotalCents;
  final int collectedCents;

  const FinancialReport({
    required this.totalCents,
    required this.paidCents,
    required this.pendingCents,
    required this.groups,
    required this.saleCount,
    required this.statusTotals,
    this.netTotalCents = 0,
    this.collectedCents = 0,
  });
}

class FinancialStatusTotal {
  final int amountCents;
  final int paidCents;
  final int pendingCents;
  final int saleCount;

  const FinancialStatusTotal({
    required this.amountCents,
    required this.paidCents,
    required this.pendingCents,
    required this.saleCount,
  });
}
