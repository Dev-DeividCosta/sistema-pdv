import '../../../../core/auth/access_control.dart';
import '../../../../core/utils/cpf_validator.dart';
import '../../../../core/utils/email_validator.dart';
import '../entities/employee.dart';
import '../repositories/employee_repository.dart';
import '../utils/employee_normalizer.dart';

class SaveEmployeeUseCase {
  final EmployeeRepository repository;

  SaveEmployeeUseCase(this.repository);

  Future<void> call(EmployeeEntity employee) {
    final name = EmployeeNormalizer.normalizePersonName(employee.name);
    final nicknameText = EmployeeNormalizer.normalizeOptionalText(employee.nickname);
    final nickname = nicknameText == null
        ? null
        : EmployeeNormalizer.normalizePersonName(nicknameText);
    final taxId = EmployeeNormalizer.normalizeTaxId(employee.taxId);
    final email = EmployeeNormalizer.normalizeOptionalText(employee.email)?.toLowerCase();

    if (name.isEmpty) {
      throw ArgumentError('O nome completo é obrigatório.');
    }
    if (taxId != null && !CpfValidator.isValid(taxId)) {
      throw ArgumentError('O CPF informado é inválido.');
    }
    if (email != null && !EmailValidator.isValid(email)) {
      throw ArgumentError('O email informado é inválido.');
    }
    final cityIds = employee.cityIds
        .map((cityId) => cityId.trim())
        .where((cityId) => cityId.isNotEmpty)
        .toSet()
        .toList();
    if (cityIds.isEmpty) {
      throw ArgumentError('Selecione pelo menos uma cidade de atuação.');
    }
    if (!_isValidPercent(employee.commissionPercent) ||
        !_isValidPercent(employee.collectionCommissionPercent)) {
      throw ArgumentError('As comissões devem ficar entre 0% e 100%.');
    }
    // Somente administrador pode criar/editar funcionarios e alterar cargo.
    // Vendedor/cobrador nao tem a permissao employees.menu: qualquer tentativa
    // de salvar funcionario (incluindo trocar o proprio cargo) e recusada aqui,
    // mesmo que alguma tela seja aberta por outro caminho.
    if (!AccessControl.has(AppPermissions.accessEmployees)) {
      throw ArgumentError(
        'Apenas um administrador pode cadastrar ou editar funcionários e cargos.',
      );
    }

    return repository.saveEmployee(
      employee.copyWith(
        name: name,
        email: email,
        nickname: nickname,
        taxId: taxId,
        cityIds: cityIds,
        role: EmployeeRole.normalize(employee.role),
      ),
    );
  }

  bool _isValidPercent(double value) => value.isFinite && value >= 0 && value <= 100;
}
