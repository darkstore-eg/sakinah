/// Strict JSON readers for the dataset format.
///
/// Strict on purpose: a missing required field, an unknown field or a value
/// of the wrong type is a rejected dataset, not a default. The dataset is
/// religious content, so a record that does not match the schema must never
/// be guessed into shape.
library;

import 'dart:convert';

Map<String, Object?> readObject(Object? value, String where) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return value.map((key, entry) => MapEntry(key.toString(), entry));
  }
  throw FormatException('$where: متوقع كائن JSON');
}

List<Object?> readList(Object? value, String where) {
  if (value is List<Object?>) return value;
  if (value is List) return value.cast<Object?>();
  throw FormatException('$where: متوقع قائمة JSON');
}

/// Rejects keys the schema does not define, so a newer or different dataset
/// cannot be read as if it were this schema.
void rejectUnknownKeys(
  Map<String, Object?> json,
  Set<String> allowed,
  String where,
) {
  final unknown = json.keys.where((key) => !allowed.contains(key)).toList();
  if (unknown.isNotEmpty) {
    throw FormatException('$where: حقول غير معروفة: ${unknown.join(', ')}');
  }
}

/// A required string field, which may be empty.
///
/// Emptiness is left to the record's own validation, so a record with a
/// missing value is withheld with a report instead of failing the whole
/// dataset at parse time.
String readText(Map<String, Object?> json, String key, String where) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('$where.$key: متوقع نص');
  }
  return value;
}

int? readOptionalInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! int) {
    throw FormatException('$key: متوقع عدد صحيح أو null');
  }
  return value;
}

String? readOptionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('$key: متوقع نص أو null');
  }
  return value.isEmpty ? null : value;
}

bool readOptionalBool(
  Map<String, Object?> json,
  String key, {
  required bool fallback,
}) {
  final value = json[key];
  if (value == null) return fallback;
  if (value is! bool) {
    throw FormatException('$key: متوقع true/false');
  }
  return value;
}

int readInt(Map<String, Object?> json, String key, String where) {
  final value = json[key];
  if (value is! int) {
    throw FormatException('$where.$key: متوقع رقم صحيح');
  }
  return value;
}

DateTime readDateTime(Map<String, Object?> json, String key, String where) {
  final raw = readText(json, key, where);
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException('$where.$key: تاريخ غير صالح ($raw)');
  }
  return parsed.toUtc();
}

DateTime? readOptionalDateTime(Map<String, Object?> json, String key) {
  final raw = readOptionalString(json, key);
  if (raw == null) return null;
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException('$key: تاريخ غير صالح ($raw)');
  }
  return parsed.toUtc();
}

/// ISO-8601 in UTC, the only date format the dataset uses.
String writeDateTime(DateTime value) => value.toUtc().toIso8601String();

/// Decodes a dataset file. Errors carry no partial result.
Map<String, Object?> decodeDatasetJson(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (error) {
    throw FormatException('ملف البيانات مش JSON صالح: ${error.message}');
  }
  return readObject(decoded, 'الملف');
}
