import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/catalogue/data/trakt_api_client.dart';

void main() {
  group('TraktApiClient', () {
    late HttpServer server;
    late TraktApiClient client;
    late Future<void> Function(HttpRequest request) responder;
    var requestCount = 0;

    setUp(() async {
      requestCount = 0;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      responder = (request) => _sendJson(request);
      server.listen((request) async {
        requestCount += 1;
        await responder(request);
      });
      client = TraktApiClient(
        clientId: 'test-client-id-123456789',
        baseUri: Uri(
          scheme: 'http',
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
        ),
      );
    });

    tearDown(() async {
      client.close();
      await server.close(force: true);
    });

    test('sends the required headers and parses a trending movie', () async {
      responder = (request) async {
        expect(request.method, 'GET');
        expect(request.uri.path, '/movies/trending');
        expect(request.uri.queryParameters['extended'], 'full');
        expect(request.uri.queryParameters['page'], '1');
        expect(request.uri.queryParameters['limit'], '5');
        expect(request.headers.value('trakt-api-version'), '2');
        expect(
          request.headers.value('trakt-api-key'),
          'test-client-id-123456789',
        );
        expect(request.headers.value(HttpHeaders.acceptHeader), 'application/json');
        await _sendJson(request, payload: [
          {
            'movie': {
              'title': 'Sample Movie',
              'year': 2024,
              'rating': 8.2,
              'ids': {'trakt': 123, 'imdb': 'tt1234567'},
            },
          },
        ]);
      };

      final titles = await client.trendingMovies(limit: 5);

      expect(titles, hasLength(1));
      expect(titles.single.title, 'Sample Movie');
      expect(titles.single.id, 'movie_123');
      expect(titles.single.year, 2024);
      expect(titles.single.rating, 8.2);
    });

    test('deduplicates concurrent requests and caches the response', () async {
      final results = await Future.wait([
        client.trendingMovies(),
        client.trendingMovies(),
      ]);

      expect(results, hasLength(2));
      expect(results.first, hasLength(1));
      expect(results.last, hasLength(1));
      expect(requestCount, 1);

      await client.trendingMovies();
      expect(requestCount, 1);
    });

    test('honours Retry-After and pauses other requests after HTTP 429', () async {
      responder = (request) => _sendJson(
        request,
        statusCode: HttpStatus.tooManyRequests,
        retryAfter: '9',
        payload: {'error': 'rate limited'},
      );

      await expectLater(
        client.trendingMovies(),
        throwsA(
          isA<TraktApiException>()
              .having((error) => error.statusCode, 'statusCode', 429)
              .having((error) => error.retryAfterSeconds, 'retryAfterSeconds', 9),
        ),
      );

      await expectLater(
        client.trendingShows(),
        throwsA(
          isA<TraktApiException>()
              .having((error) => error.statusCode, 'statusCode', 429)
              .having((error) => error.retryAfterSeconds, 'retryAfterSeconds', 9),
        ),
      );

      expect(requestCount, 1);
    });

    test('uses X-Ratelimit reset time when Retry-After is absent', () async {
      final resetAt = DateTime.now().toUtc().add(const Duration(seconds: 20));
      responder = (request) => _sendJson(
        request,
        statusCode: HttpStatus.tooManyRequests,
        rateLimit: jsonEncode({'until': resetAt.toIso8601String()}),
        payload: {'error': 'rate limited'},
      );

      await expectLater(
        client.trendingMovies(),
        throwsA(
          isA<TraktApiException>().having(
            (error) => error.retryAfterSeconds,
            'retryAfterSeconds',
            inInclusiveRange(1, 20),
          ),
        ),
      );
      expect(requestCount, 1);
    });

    test('uses a bounded fallback cooldown when rate-limit headers are absent', () async {
      responder = (request) => _sendJson(
        request,
        statusCode: HttpStatus.tooManyRequests,
        payload: {'error': 'rate limited'},
      );

      await expectLater(
        client.trendingMovies(),
        throwsA(
          isA<TraktApiException>().having(
            (error) => error.retryAfterSeconds,
            'retryAfterSeconds',
            inInclusiveRange(30, 35),
          ),
        ),
      );
      expect(requestCount, 1);
    });

    test('reports temporary upstream outages and prevents immediate retries', () async {
      responder = (request) => _sendJson(
        request,
        statusCode: HttpStatus.serviceUnavailable,
        retryAfter: '12',
        payload: {'error': 'temporarily unavailable'},
      );

      await expectLater(
        client.trendingMovies(),
        throwsA(
          isA<TraktApiException>()
              .having((error) => error.statusCode, 'statusCode', 503)
              .having((error) => error.retryAfterSeconds, 'retryAfterSeconds', 12),
        ),
      );

      await expectLater(
        client.popularMovies(),
        throwsA(
          isA<TraktApiException>()
              .having((error) => error.statusCode, 'statusCode', 503)
              .having((error) => error.retryAfterSeconds, 'retryAfterSeconds', 12),
        ),
      );
      expect(requestCount, 1);
    });

    test('turns malformed JSON into a safe catalogue error', () async {
      responder = (request) async {
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.json;
        request.response.write('{not valid json');
        await request.response.close();
      };

      await expectLater(
        client.trendingMovies(),
        throwsA(
          isA<TraktApiException>().having(
            (error) => error.message,
            'message',
            contains('invalid data'),
          ),
        ),
      );
    });

    test('reports an invalid Client ID without making a request', () async {
      final unconfigured = TraktApiClient(clientId: '', baseUri: clientBaseUri);

      await expectLater(
        unconfigured.trendingMovies(),
        throwsA(isA<TraktApiException>()),
      );

      expect(requestCount, 0);
      unconfigured.close();
    });

    Uri get clientBaseUri => Uri(
      scheme: 'http',
      host: InternetAddress.loopbackIPv4.address,
      port: server.port,
    );
  });
}

Future<void> _sendJson(
  HttpRequest request, {
  int statusCode = HttpStatus.ok,
  Object payload = const [
    {
      'movie': {
        'title': 'Sample Movie',
        'year': 2024,
        'ids': {'trakt': 123},
      },
    },
  ],
  String? retryAfter,
  String? rateLimit,
}) async {
  request.response.statusCode = statusCode;
  request.response.headers.contentType = ContentType.json;
  if (retryAfter != null) request.response.headers.set('Retry-After', retryAfter);
  if (rateLimit != null) request.response.headers.set('X-Ratelimit', rateLimit);
  request.response.write(jsonEncode(payload));
  await request.response.close();
}
