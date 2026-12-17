class FinancialQuery {
  final String? cityId;
  final List<String> allowedCityIds;
  final String? employeeId;
  final DateTime startDate;
  final DateTime endDate;
  final List<String> statuses;

  FinancialQuery({
    required this.cityId,
    List<String> allowedCityIds = const [],
    required this.employeeId,
    required DateTime startDate,
    required DateTime endDate,
    required List<String> statuses,
  })  : allowedCityIds = List.unmodifiable(allowedCityIds.toSet().toList()..sort()),
        startDate = DateTime(startDate.year, startDate.month, startDate.day),
        endDate = DateTime(endDate.year, endDate.month, endDate.day),
        statuses = List.unmodifiable(statuses.toSet().toList()..sort());

  @override
  bool operator ==(Object other) =>
      other is FinancialQuery &&
      other.cityId == cityId &&
      _cityIdsKey(other.allowedCityIds) == _cityIdsKey(allowedCityIds) &&
      other.employeeId == employeeId &&
      other.startDate == startDate &&
      other.endDate == endDate &&
      _statusKey(other.statuses) == _statusKey(statuses);

  @override
  int get hashCode => Object.hash(
        cityId,
        _cityIdsKey(allowedCityIds),
        employeeId,
        startDate,
        endDate,
        _statusKey(statuses),
      );

  static String _cityIdsKey(List<String> values) => values.join('|');

  static String _statusKey(List<String> values) => values.join('|');
}
