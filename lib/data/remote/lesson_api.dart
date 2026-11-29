import 'dart:async';

import '../../domain/lesson.dart';
import 'lesson_codec.dart';

abstract interface class LessonTransport {
  Future<Object?> fetchLessons(LessonMode mode);
}

final class LessonRequestException implements Exception {
  const LessonRequestException({this.offline = false});

  final bool offline;
}

final class LessonApi {
  LessonApi(this._transport);

  final LessonTransport _transport;

  Future<List<Lesson>> fetch(LessonMode mode) async {
    try {
      final response = await _transport
          .fetchLessons(mode)
          .timeout(const Duration(seconds: 5));
      return LessonCodec.decodeList(response);
    } on TimeoutException {
      throw const LessonRequestException();
    } on FormatException {
      throw const LessonRequestException();
    }
  }
}
