import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/core/network/api_exception.dart';

DioException _error(
  DioExceptionType type, {
  int? status,
  Object? data,
}) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: type,
    response: status == null
        ? null
        : Response(requestOptions: options, statusCode: status, data: data),
  );
}

void main() {
  test('timeouts give a timeout message', () {
    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      expect(
        ApiException.fromDio(_error(type)).message,
        'The request timed out. Please try again.',
      );
    }
  });

  test('connection error means no internet', () {
    expect(
      ApiException.fromDio(_error(DioExceptionType.connectionError)).message,
      'No internet connection.',
    );
  });

  test('cancel gives a cancelled message', () {
    expect(
      ApiException.fromDio(_error(DioExceptionType.cancel)).message,
      'The request was cancelled.',
    );
  });

  test('server message is used when the response has one', () {
    final e = ApiException.fromDio(
      _error(
        DioExceptionType.badResponse,
        status: 400,
        data: {'message': 'Ingredient list is invalid'},
      ),
    );

    expect(e.message, 'Ingredient list is invalid');
    expect(e.statusCode, 400);
  });

  test('reads a nested error message and a plain error string', () {
    expect(
      ApiException.fromDio(
        _error(
          DioExceptionType.badResponse,
          status: 400,
          data: {
            'error': {'message': 'Nested'},
          },
        ),
      ).message,
      'Nested',
    );
    expect(
      ApiException.fromDio(
        _error(
          DioExceptionType.badResponse,
          status: 400,
          data: {'error': 'Plain'},
        ),
      ).message,
      'Plain',
    );
  });

  test('status codes without a server message get a friendly text', () {
    String messageFor(int status) => ApiException.fromDio(
      _error(DioExceptionType.badResponse, status: status),
    ).message;

    expect(messageFor(422), contains('check the submitted information'));
    expect(messageFor(401), contains('not authorized'));
    expect(messageFor(404), contains('not found'));
    expect(messageFor(429), contains('busy'));
    expect(messageFor(503), contains('temporarily unavailable'));
    expect(messageFor(418), contains('could not complete'));
  });

  test('unknown error type gives a generic message', () {
    expect(
      ApiException.fromDio(_error(DioExceptionType.unknown)).message,
      'Something went wrong. Please try again.',
    );
  });

  test('toString returns the message', () {
    expect(const ApiException(message: 'Oops').toString(), 'Oops');
  });
}
