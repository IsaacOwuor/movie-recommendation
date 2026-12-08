import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:next_reel/services/tmdb_service.dart';

void main() {
  test('searchMovies parses TMDB results and sends the query', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/3/search/movie');
      expect(request.url.queryParameters['query'], 'Arrival');
      expect(request.url.queryParameters['include_adult'], 'false');
      return http.Response(
        jsonEncode({
          'results': [
            {
              'id': 329865,
              'title': 'Arrival',
              'overview': 'A linguist studies an alien arrival.',
              'release_date': '2016-11-10',
              'vote_average': 7.6,
              'poster_path': '/arrival.jpg',
            },
          ],
        }),
        200,
      );
    });
    final service = TmdbService(apiKey: 'test-key', client: client);

    final movies = await service.searchMovies('Arrival');

    expect(movies, hasLength(1));
    expect(movies.single.title, 'Arrival');
    expect(movies.single.year, '2016');
    expect(movies.single.rating, 7.6);
    service.close();
  });

  test('similarMovies requests the selected movie recommendations', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/3/movie/329865/similar');
      return http.Response('{"results":[]}', 200);
    });
    final service = TmdbService(apiKey: 'test-key', client: client);

    final movies = await service.similarMovies(329865);

    expect(movies, isEmpty);
    service.close();
  });

  test('reports rejected TMDB API keys clearly', () async {
    final service = TmdbService(
      apiKey: 'bad-key',
      client: MockClient((_) async => http.Response('{}', 401)),
    );

    await expectLater(
      service.searchMovies('Arrival'),
      throwsA(isA<TmdbException>()),
    );
    service.close();
  });
}