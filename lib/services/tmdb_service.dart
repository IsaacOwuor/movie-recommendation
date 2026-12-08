import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/movie.dart';

class TmdbService {
  TmdbService({required this.apiKey, http.Client? client})
    : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  Future<List<Movie>> searchMovies(String query) async {
    final response = await _client.get(
      Uri.https('api.themoviedb.org', '/3/search/movie', {
        'api_key': apiKey,
        'query': query,
        'include_adult': 'false',
      }),
    );
    return _decodeMovies(response);
  }

  Future<List<Movie>> similarMovies(int movieId) async {
    final response = await _client.get(
      Uri.https('api.themoviedb.org', '/3/movie/$movieId/similar', {
        'api_key': apiKey,
      }),
    );
    return _decodeMovies(response);
  }

  List<Movie> _decodeMovies(http.Response response) {
    if (response.statusCode == 401) {
      throw const TmdbException(
        'That API key was not accepted. Check it in settings and try again.',
      );
    }
    if (response.statusCode == 429) {
      throw const TmdbException(
        'Too many requests right now. Give it a moment and try again.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const TmdbException(
        'Movie search is unavailable right now. Please try again.',
      );
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final results = payload['results'] as List<dynamic>? ?? const [];
    return results
        .whereType<Map<String, dynamic>>()
        .map(Movie.fromJson)
        .toList();
  }

  void close() => _client.close();
}

class TmdbException implements Exception {
  const TmdbException(this.message);

  final String message;

  @override
  String toString() => message;
}