// Feature: The API call interceptor contract, which decides through a
// handler what happens to a call before it is sent and when it fails.
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../support/fakes.dart';

/// Sample interceptor, as a host writes one: it adds a device id, refuses
/// calls to retired paths, and retries a timed-out call once.
final class SampleDeviceInterceptor implements ApiCallInterceptor {
  const SampleDeviceInterceptor(this.deviceId);

  final String deviceId;

  @override
  Future<void> onRequest(ApiCall call, ApiCallRequestHandler handler) async {
    if (call.uri.path.startsWith('/legacy/')) {
      handler.reject(const ApiException(type: ApiExceptionType.clientError));
      return;
    }
    call.headers['X-Device-Id'] = deviceId;
    handler.next(call);
  }

  @override
  Future<void> onError(
    ApiCall call,
    ApiException exception,
    ApiCallErrorHandler handler,
  ) async {
    if (exception.type == ApiExceptionType.timeout && !call.isRetry) {
      handler.retry();
    } else {
      handler.next(exception);
    }
  }
}

void main() {
  const interceptor = SampleDeviceInterceptor('device-1');

  ApiCall callTo(String path, {bool isRetry = false}) => ApiCall(
    method: ApiMethod.get,
    uri: Uri.parse('https://api.example.test$path'),
    owner: 'accounts',
    isRetry: isRetry,
  );

  group('Given a call to a current path', () {
    test('When the interceptor runs before it is sent, '
        'Then it sets its header and lets the same call go on', () async {
      // Given
      final call = callTo('/accounts');
      final handler = RecordingApiCallRequestHandler();

      // When
      await interceptor.onRequest(call, handler);

      // Then
      expect(handler.decisions, hasLength(1));
      expect(handler.decisions.single.$1, 'next');
      expect(handler.decisions.single.$2, same(call));
      expect(call.headers['x-device-id'], 'device-1');
    });
  });

  group('Given a call to a retired path', () {
    test('When the interceptor runs before it is sent, '
        'Then it rejects the call and sets no header', () async {
      // Given
      final call = callTo('/legacy/accounts');
      final handler = RecordingApiCallRequestHandler();

      // When
      await interceptor.onRequest(call, handler);

      // Then
      expect(handler.decisions, [
        ('reject', const ApiException(type: ApiExceptionType.clientError)),
      ]);
      expect(call.headers, isEmpty);
    });
  });

  group('Given a call that timed out the first time', () {
    test('When the interceptor sees the failure, '
        'Then it asks for one retry', () async {
      // Given
      final handler = RecordingApiCallErrorHandler();

      // When
      await interceptor.onError(
        callTo('/accounts'),
        const ApiException(type: ApiExceptionType.timeout),
        handler,
      );

      // Then
      expect(handler.decisions, [('retry', null)]);
    });
  });

  group('Given a retried call that timed out again', () {
    test('When the interceptor sees the failure, '
        'Then it passes the exception on', () async {
      // Given
      final handler = RecordingApiCallErrorHandler();
      const exception = ApiException(type: ApiExceptionType.timeout);

      // When
      await interceptor.onError(
        callTo('/accounts', isRetry: true),
        exception,
        handler,
      );

      // Then
      expect(handler.decisions, [('next', exception)]);
    });
  });
}
