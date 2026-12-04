/// 서버 JSON을 모델로 옮길 때 쓰는 공용 도우미.
List<T> jsonList<T>(Object? value, T Function(Map<String, dynamic>) parse) =>
    value is List
    ? value
          .whereType<Map>()
          .map((item) => parse(Map<String, dynamic>.from(item)))
          .toList()
    : <T>[];

Map<String, dynamic>? jsonMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

String jsonString(Object? value, [String fallback = '']) =>
    value?.toString() ?? fallback;

String? jsonStringOrNull(Object? value) => value?.toString();

int jsonInt(Object? value, [int fallback = 0]) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? fallback;

/// ISO 8601 문자열을 기기 현지 시각으로 바꾼다. 비었거나 잘못된 값은 null.
DateTime? jsonDate(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '')?.toLocal();
