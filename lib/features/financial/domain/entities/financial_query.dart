class FinancialQuery {
  final String? cityId;
  final String? employeeId;
  /// When non-null, city filtering must remain within this allow-list.
  final List<String>? allowedCityIds;
  final DateTime startDate;
  final DateTime endDate;
  final List<String> statuses;

  FinancialQuery({
    required this.cityId,
    required this.employeeId,
    List<String>? allowedCityIds,
    required DateTime startDate,
    required DateTime endDate,
    required List<String> statuses,
  })  : startDate = DateTime(startDate.year, startDate.month, startDate.day),
        endDate = DateTime(endDate.year, endDate.month, endDate.day),
        allowedCityIds = allowedCityIds == null
            ? null
            : List.unmodifiable(allowedCityIds.toSet().toList()..sort()),
        statuses = List.unmodifiable(statuses.toSet().toList()..sort());

  @override
  bool operator ==(Object other) =>
      other is FinancialQuery &&
      other.cityId == cityId &&
      other.employeeId == employeeId &&
      _cityKey(other.allowedCityIds) == _cityKey(allowedCityIds) &&
      other.startDate == startDate &&
      other.endDate == endDate &&
      _statusKey(other.statuses) == _statusKey(statuses);

  @override
  int get hashCode => Object.hash(
        cityId,
        employeeId,
        _cityKey(allowedCityIds),
        startDate,
        endDate,
        _statusKey(statuses),
      );

  static String _cityKey(List<String>? values) => values?.join('|') ?? '*';
  static String _statusKey(List<String> values) => values.join('|');
}
