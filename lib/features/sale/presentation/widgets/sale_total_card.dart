import 'package:flutter/material.dart';

class SaleTotalCard extends StatelessWidget {
  final int subtotalCents;
  final int discountCents;
  final int totalCents;
  final int entryCents;

  const SaleTotalCard({
    super.key,
    required this.subtotalCents,
    required this.discountCents,
    required this.totalCents,
    this.entryCents = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1F6F5B),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _line('Subtotal', subtotalCents),
          if (discountCents > 0) ...[
            const SizedBox(height: 6),
            _line('Desconto', -discountCents),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: Colors.white38, height: 1),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'TOTAL',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _money(totalCents),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (entryCents > 0) ...[
            const SizedBox(height: 10),
            _line('Entrada paga no ato', entryCents),
            const SizedBox(height: 4),
            _line(
              'Saldo a parcelar',
              (totalCents - entryCents).clamp(0, totalCents).toInt(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(String label, int cents) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70)),
        Text(_money(cents), style: const TextStyle(color: Colors.white)),
      ],
    );
  }

  String _money(int cents) {
    final signal = cents < 0 ? '-' : '';
    final value = (cents.abs() / 100).toStringAsFixed(2).replaceAll('.', ',');
    return '${signal}R\$ $value';
  }
}
