import 'package:uuid/uuid.dart';

/// Gera UUID v4 para identificadores criados pelo aplicativo.
String generateUuidV4() => const Uuid().v4();

bool isUuid(String value) => RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    ).hasMatch(value);
