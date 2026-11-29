import '../../domain/entities/employee.dart';

class EmployeeModel {
  final String id;
  final String nome;
  final String? apelido;
  final String? cpf;
  final bool isAtivo;
  final DateTime createdAt;
  final double commissionPercent;
  final double collectionCommissionPercent;
  final String tipo;

  const EmployeeModel({
    required this.id,
    required this.nome,
    this.apelido,
    this.cpf,
    required this.isAtivo,
    required this.createdAt,
    this.commissionPercent = 10,
    this.collectionCommissionPercent = 10,
    this.tipo = 'Vendedor',
  });

  factory EmployeeModel.fromRow(Map<String, dynamic> row) {
    return EmployeeModel(
      id: row['id'] as String,
      nome: row['nome'] as String,
      apelido: row['apelido'] as String?,
      cpf: row['cpf'] as String?,
      isAtivo: (row['is_ativo'] as int? ?? 1) == 1,
      commissionPercent: (row['commission_percent'] as num?)?.toDouble() ?? 10,
      collectionCommissionPercent:
          (row['collection_commission_percent'] as num?)?.toDouble() ?? 10,
      tipo: row['tipo'] as String? ?? 'Vendedor',
      createdAt:
          DateTime.tryParse(row['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  EmployeeEntity toEntity() {
    return EmployeeEntity(
      id: id,
      nome: nome,
      apelido: apelido,
      cpf: cpf,
      isAtivo: isAtivo,
      createdAt: createdAt,
      commissionPercent: commissionPercent,
      collectionCommissionPercent: collectionCommissionPercent,
      tipo: tipo,
    );
  }
}
