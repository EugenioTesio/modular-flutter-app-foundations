// Feature: The call an API call interceptor sees.
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  group('Given a call built with only a method and an address', () {
    final call = ApiCall(
      method: ApiMethod.get,
      uri: Uri.parse('https://api.example.test/accounts'),
    );

    test('When its optional fields are read, '
        'Then it belongs to the host, is not a retry, and has no headers', () {
      // When
      final owner = call.owner;
      final isRetry = call.isRetry;
      final headers = call.headers;

      // Then
      expect(owner, isNull);
      expect(isRetry, isFalse);
      expect(headers, isEmpty);
    });
  });

  group('Given a call built with a Content-Type header', () {
    final given = {'Content-Type': 'application/json'};
    late ApiCall call;

    setUp(() {
      call = ApiCall(
        method: ApiMethod.post,
        uri: Uri.parse('https://api.example.test/transfers'),
        headers: given,
      );
    });

    test('When a header is read or set in another case, '
        'Then the names compare without case and keep the first spelling', () {
      // When
      final contentType = call.headers['content-type'];
      call.headers['CONTENT-TYPE'] = 'text/plain';

      // Then
      expect(contentType, 'application/json');
      expect(call.headers.keys, ['Content-Type']);
      expect(call.headers['Content-Type'], 'text/plain');
    });

    test('When a header is added, '
        'Then the map the call was built from stays unchanged', () {
      // When
      call.headers['X-Device-Id'] = 'device-1';

      // Then
      expect(given, {'Content-Type': 'application/json'});
    });
  });

  group('Given a retried call that carries a token and a query', () {
    final call = ApiCall(
      method: ApiMethod.get,
      uri: Uri.parse(
        'https://api.example.test/accounts?email=ada%40example.test',
      ),
      owner: 'accounts',
      isRetry: true,
      headers: {'Authorization': 'Bearer secret-token'},
    );

    test('When it is printed, '
        'Then it shows the names but no header or query value', () {
      // When
      final printed = call.toString();

      // Then
      expect(
        printed,
        'ApiCall(get /accounts, owner: accounts, retry, '
        'queryParams: [email], headers: [Authorization])',
      );
      expect(printed, isNot(contains('secret-token')));
      expect(printed, isNot(contains('ada')));
    });
  });
}
