import 'package:uuid/uuid.dart';

const String _urlNamespace = '6ba7b811-9dad-11d1-80b4-00c04fd430c8';

String generateUuidV4() => const Uuid().v4();

String generateUuidV5(String name) => const Uuid().v5(_urlNamespace, name);

bool isUuid(String value) => RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    ).hasMatch(value);