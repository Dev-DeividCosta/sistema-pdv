import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/forms/app_form_components.dart';
import '../../../../core/widgets/forms/app_form_layout.dart';

class FinancialCompanyPeriodPage extends StatefulWidget {
  final List<DateTime> availableMonths;

  const FinancialCompanyPeriodPage({
    super.key,
    required this.availableMonths,
  });

  @override
  State<FinancialCompanyPeriodPage> createState() =>
      _FinancialCompanyPeriodPageState();
}

class _FinancialCompanyPeriodPageState
    extends State<FinancialCompanyPeriodPage> {
  late final TextEditingController _startDateController;
  late final TextEditingController _endDateController;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime? get _startDate => _parseDate(_startDateController.text);
  DateTime? get _endDate => _parseDate(_endDateController.text);

  bool get _canContinue =>
      _startDate != null &&
      _endDate != null &&
      !_endDate!.isBefore(_startDate!);

  @override
  void initState() {
    super.initState();
    final today = _today;
    _startDateController = TextEditingController(
      text: _formatDate(DateTime(today.year, today.month, 1)),
    );
    _endDateController = TextEditingController(text: _formatDate(today));
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  void _setRange(DateTime start, DateTime end) => setState(() {
        _startDateController.text = _formatDate(start);
        _endDateController.text = _formatDate(end);
      });

  void _setThisMonth() {
    final today = _today;
    _setRange(DateTime(today.year, today.month, 1), today);
  }

  void _setLastMonth() {
    final today = _today;
    _setRange(
      DateTime(today.year, today.month - 1, 1),
      DateTime(today.year, today.month, 0),
    );
  }

  void _setAllTime() {
    if (widget.availableMonths.isEmpty) return;
    final earliest = widget.availableMonths.reduce(
      (a, b) => a.isBefore(b) ? a : b,
    );
    final latest = widget.availableMonths.reduce(
      (a, b) => a.isAfter(b) ? a : b,
    );
    _setRange(
      DateTime(earliest.year, earliest.month, 1),
      DateTime(latest.year, latest.month + 1, 0),
    );
  }

  DateTime? _parseDate(String value) {
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value.trim());
    if (match == null) return null;
    final day = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final year = int.tryParse(match.group(3)!);
    if (day == null || month == null || year == null || year == 0) return null;
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) return null;
    return date;
  }

  void _applyRange() {
    final start = _startDate;
    final end = _endDate;
    if (start == null || end == null || end.isBefore(start)) return;
    Navigator.of(context).pop(DateTimeRange(start: start, end: end));
  }

  @override
  Widget build(BuildContext context) {
    final startDate = _startDate;
    final endDate = _endDate;

    return AppFormLayout(
      title: 'Selecionar período',
      appBarColor: AppMenuColors.company,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(
              'Selecione o período para consultar o resumo financeiro das cidades.',
              style: TextStyle(color: Colors.white70, height: 1.4),
            ),
          ),
          AppFormSection(
            icon: Icons.date_range_outlined,
            title: 'Período',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    _QuickRangeButton(
                      label: 'Este mês',
                      onPressed: _setThisMonth,
                    ),
                    _QuickRangeButton(
                      label: 'Mês passado',
                      onPressed: _setLastMonth,
                    ),
                    _QuickRangeButton(
                      label: 'Todo o período',
                      onPressed: _setAllTime,
                      enabled: widget.availableMonths.isNotEmpty,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DateInputField(
                        label: 'Data inicial',
                        controller: _startDateController,
                        icon: Icons.calendar_today_outlined,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _DateInputField(
                        label: 'Data final',
                        controller: _endDateController,
                        icon: Icons.event_available_outlined,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                if (startDate == null || endDate == null) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Digite as datas no formato DD/MM/AAAA.',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                  ),
                ] else if (endDate.isBefore(startDate)) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'A data final deve ser igual ou posterior à data inicial.',
                    style: TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _canContinue ? _applyRange : null,
              icon: const Icon(Icons.query_stats_outlined),
              label: const Text('VER RESULTADOS'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppMenuColors.company,
                disabledBackgroundColor: Colors.grey[700],
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final ValueChanged<String> onChanged;

  const _DateInputField({
    required this.label,
    required this.controller,
    required this.icon,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: TextInputType.datetime,
        inputFormatters: const [_DateSlashInputFormatter()],
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          hintText: 'DD/MM/AAAA',
          hintStyle: const TextStyle(color: Colors.white38),
          labelStyle: const TextStyle(color: Colors.white70),
          prefixIcon: Icon(icon, color: Colors.white54, size: 19),
          filled: true,
          fillColor: const Color(0xFF424242),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      );
}

class _DateSlashInputFormatter extends TextInputFormatter {
  const _DateSlashInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    var digitsBeforeCursor = newValue.text
        .substring(
          0,
          newValue.selection.extentOffset
              .clamp(0, newValue.text.length)
              .toInt(),
        )
        .replaceAll(RegExp(r'\D'), '')
        .length;
    final oldDigits = oldValue.text.replaceAll(RegExp(r'\D'), '');
    final deletedOnlySeparator =
        oldDigits == digits && newValue.text.length < oldValue.text.length;

    if (deletedOnlySeparator && digits.isNotEmpty) {
      final oldCursor = oldValue.selection.extentOffset;
      final newCursor = newValue.selection.extentOffset;
      final removeAt = newCursor < oldCursor
          ? digitsBeforeCursor - 1
          : digitsBeforeCursor;
      if (removeAt >= 0 && removeAt < digits.length) {
        digits = digits.substring(0, removeAt) + digits.substring(removeAt + 1);
        digitsBeforeCursor =
            newCursor < oldCursor ? removeAt : digitsBeforeCursor;
      }
    }

    if (digits.length > 8) digits = digits.substring(0, 8);
    if (digitsBeforeCursor > digits.length) digitsBeforeCursor = digits.length;

    final formatted = _applyDateMask(digits);
    final cursor = _cursorAfterDigits(formatted, digitsBeforeCursor);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  String _applyDateMask(String digits) {
    if (digits.length < 2) return digits;
    final day = digits.substring(0, 2);
    if (digits.length == 2) return '$day/';

    final monthEnd = digits.length < 4 ? digits.length : 4;
    final month = digits.substring(2, monthEnd);
    if (digits.length < 4) return '$day/$month';

    final year = digits.substring(4);
    return '$day/$month/$year';
  }

  int _cursorAfterDigits(String formatted, int digitsToSkip) {
    if (digitsToSkip <= 0) return 0;
    var digitsSeen = 0;
    for (var index = 0; index < formatted.length; index++) {
      if (formatted[index] != '/') digitsSeen++;
      if (digitsSeen == digitsToSkip) {
        var position = index + 1;
        if (position < formatted.length && formatted[position] == '/') {
          position++;
        }
        return position;
      }
    }
    return formatted.length;
  }
}

class _QuickRangeButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool enabled;

  const _QuickRangeButton({
    required this.label,
    required this.onPressed,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white70,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          visualDensity: VisualDensity.compact,
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      );
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
