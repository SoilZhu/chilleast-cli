import 'dart:convert';
import 'dart:io';

/// Output format for CLI responses.
enum OutputFormat {
  json,
  human,
}

/// Structured error payload returned in JSON mode and formatted in human mode.
class CliError {
  const CliError({
    required this.code,
    required this.message,
    required this.exitCode,
    this.retryable = false,
    this.hint,
    this.details,
  });

  final String code;
  final String message;
  final int exitCode;
  final bool retryable;
  final String? hint;
  final Map<String, dynamic>? details;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'message': message,
        'retryable': retryable,
        if (hint != null) 'hint': hint,
        if (details != null) 'details': details,
      };
}

/// Handles formatting and routing output to stdout/stderr.
class CliOutput {
  CliOutput({
    required this.format,
    this.fields,
    this.limit,
    this.offset,
    this.quiet = false,
    this.verbose = false,
    StringSink? out,
    StringSink? err,
  })  : _out = out ?? stdout,
        _err = err ?? stderr;

  final OutputFormat format;
  final List<String>? fields;
  final int? limit;
  final int? offset;
  final bool quiet;
  final bool verbose;
  final StringSink _out;
  final StringSink _err;

  /// Emits a successful response.
  void writeSuccess(
    Object? data, {
    String? command,
    Map<String, dynamic>? meta,
    bool applyListSlicing = true,
  }) {
    final processed = _transformData(data, applyListSlicing: applyListSlicing);
    final mergedMeta = <String, dynamic>{
      if (command != null) 'command': command,
      if (processed.meta != null) ...processed.meta!,
      if (meta != null) ...meta,
    };

    if (format == OutputFormat.json) {
      final envelope = <String, dynamic>{
        'ok': true,
        'data': processed.data,
        if (mergedMeta.isNotEmpty) 'meta': mergedMeta,
      };
      _out.writeln(jsonEncode(envelope));
      return;
    }

    _writeHumanSuccess(processed.data, mergedMeta);
  }

  /// Emits an error response.
  void writeError(CliError error, {String? command, StackTrace? stackTrace}) {
    if (format == OutputFormat.json) {
      final envelope = <String, dynamic>{
        'ok': false,
        'error': error.toJson(),
        if (command != null) 'meta': <String, dynamic>{'command': command},
      };
      _out.writeln(jsonEncode(envelope));
      if (verbose && stackTrace != null) {
        _err.writeln(stackTrace);
      }
      return;
    }

    _err.writeln('Error [${error.code}]: ${error.message}');
    if (error.hint != null) {
      _err.writeln('Hint: ${error.hint}');
    }
    if (error.details != null && error.details!.isNotEmpty) {
      _err.writeln(
        const JsonEncoder.withIndent('  ').convert(error.details),
      );
    }
    if (verbose && stackTrace != null) {
      _err.writeln(stackTrace);
    }
  }

  /// Writes diagnostic logs strictly to stderr.
  void log(String message) {
    if (quiet || !verbose) return;
    _err.writeln('[chilleast] $message');
  }

  /// Writes a non-verbose user-facing notice strictly to stderr (suppressed by `--quiet`).
  void writeNotice(String message) {
    if (quiet) return;
    _err.writeln('[chilleast] $message');
  }

  /// Writes an interactive prompt strictly to stderr without a trailing newline.
  void writePrompt(String message) {
    _err.write(message);
  }

  ({Object? data, Map<String, dynamic>? meta}) _transformData(
    Object? raw, {
    required bool applyListSlicing,
  }) {
    var data = _normalizeJson(raw);
    Map<String, dynamic>? sliceMeta;

    if (applyListSlicing && data is List) {
      final total = data.length;
      final start = (offset ?? 0).clamp(0, total);
      final end =
          limit != null ? (start + limit!).clamp(start, total) : total;
      final sliced = data.sublist(start, end);
      data = sliced;
      sliceMeta = <String, dynamic>{
        'total': total,
        'count': sliced.length,
        if (offset != null) 'offset': start,
        if (limit != null) 'limit': limit,
      };
    }

    if (fields != null && fields!.isNotEmpty) {
      data = _projectFields(data, fields!.toSet());
    }

    return (data: data, meta: sliceMeta);
  }

  Object? _projectFields(Object? value, Set<String> allowed) {
    if (value is Map<String, dynamic>) {
      return <String, dynamic>{
        for (final entry in value.entries)
          if (allowed.contains(entry.key)) entry.key: entry.value,
      };
    }
    if (value is List) {
      return value.map((item) => _projectFields(item, allowed)).toList();
    }
    return value;
  }

  void _writeHumanSuccess(Object? data, Map<String, dynamic> meta) {
    if (data == null) {
      _out.writeln('OK');
      return;
    }
    if (data is String) {
      _out.writeln(data);
      return;
    }
    _out.writeln(const JsonEncoder.withIndent('  ').convert(data));
    if (meta.isNotEmpty) {
      _err.writeln(
        'meta: ${meta.entries.map((e) => '${e.key}=${e.value}').join(', ')}',
      );
    }
  }
}

/// Recursively converts Dart model objects (with `toJson()`) into JSON-safe values.
Object? _normalizeJson(Object? value) {
  if (value == null || value is num || value is bool || value is String) {
    return value;
  }
  if (value is DateTime) {
    return value.toIso8601String();
  }
  if (value is List) {
    return value.map(_normalizeJson).toList();
  }
  if (value is Set) {
    return value.map(_normalizeJson).toList();
  }
  if (value is Map) {
    return <String, dynamic>{
      for (final entry in value.entries)
        entry.key.toString(): _normalizeJson(entry.value),
    };
  }
  // Fallback: invoke dynamic toJson() if available on SDK models.
  try {
    final dynamic dyn = value;
    final Object? encoded = dyn.toJson();
    return _normalizeJson(encoded);
  } on NoSuchMethodError {
    return value.toString();
  }
}
