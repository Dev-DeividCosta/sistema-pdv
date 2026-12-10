import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/employee.dart';

class EmployeeLinkCodeSection extends StatefulWidget {
  final EmployeeEntity employee;

  const EmployeeLinkCodeSection({
    super.key,
    required this.employee,
  });

  @override
  State<EmployeeLinkCodeSection> createState() => _EmployeeLinkCodeSectionState();
}

class _EmployeeLinkCodeSectionState extends State<EmployeeLinkCodeSection> {
  String? _code;
  DateTime? _expiresAt;
  bool _loading = true;
  bool _generating = false;
  String? _error;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _loadCurrentCode();
  }

  Future<void> _loadCurrentCode() async {
    try {
      final response = await _client.rpc(
        'get_employee_link_code',
        params: {'p_employee_id': widget.employee.id},
      );
      final row = response is List && response.isNotEmpty ? response.first : response;
      if (row is Map && mounted) {
        setState(() {
          _code = row['code']?.toString();
          _expiresAt = DateTime.tryParse(row['expires_at']?.toString() ?? '')?.toLocal();
          _error = null;
        });
      } else if (widget.employee.email?.isNotEmpty == true) {
        await _generateCode();
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Não foi possível consultar o código atual.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _generateCode() async {
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final response = await _client.rpc(
        'create_employee_link_code',
        params: {'p_employee_id': widget.employee.id},
      );
      final row = response is List && response.isNotEmpty ? response.first : response;
      if (row is! Map || row['code'] == null) {
        throw const FormatException('Resposta de código inválida.');
      }
      if (mounted) {
        setState(() {
          _code = row['code'].toString();
          _expiresAt = DateTime.tryParse(row['expires_at']?.toString() ?? '')?.toLocal();
        });
        _copyCode(showMessage: false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Novo código gerado e copiado.')),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Não foi possível gerar o código.');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  void _copyCode({bool showMessage = true}) {
    final code = _code;
    if (code == null || code.isEmpty) return;
    Clipboard.setData(ClipboardData(text: code));
    if (showMessage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Código copiado.')),
      );
    }
  }

  String _expiryLabel() {
    final expiresAt = _expiresAt;
    if (expiresAt == null) return 'Validade definida pelo servidor';
    final local = expiresAt.toLocal();
    return 'Válido até ${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Vínculo de acesso',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            widget.employee.email?.isNotEmpty == true
                ? 'Email: ${widget.employee.email}'
                : 'Cadastre o email Google antes de gerar o código.',
            style: TextStyle(color: Colors.grey[300]),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const LinearProgressIndicator()
          else if (code != null && code.isNotEmpty) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    code,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 6,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar código',
                  onPressed: () => _copyCode(),
                  icon: const Icon(Icons.copy, color: Colors.white),
                ),
              ],
            ),
            Text(_expiryLabel(), style: TextStyle(color: Colors.grey[400])),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _generating ? null : _generateCode,
              icon: const Icon(Icons.refresh),
              label: const Text('GERAR NOVO CÓDIGO'),
            ),
          ] else
            FilledButton.icon(
              onPressed: _generating || widget.employee.email?.isEmpty != false
                  ? null
                  : _generateCode,
              icon: _generating
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.key),
              label: const Text('GERAR CÓDIGO DE VÍNCULO'),
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    );
  }
}
