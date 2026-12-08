class Movie {
  const Movie({
    required this.id,
    required this.title,
    required this.overview,
    required this.releaseDate,
    required this.rating,
    required this.posterPath,
  });

  final int id;
  final String title;
  final String overview;
  final String releaseDate;
  final double rating;
  final String? posterPath;

  String get year => releaseDate.length >= 4 ? releaseDate.substring(0, 4) : '—';

  String? get posterUrl => posterPath == null
      ? null
      : 'https://image.tmdb.org/t/p/w342$posterPath';

  factory Movie.fromJson(Map<String, dynamic> json) {
    return Movie(
      id: json['id'] as int,
      title: (json['title'] as String?) ?? 'Untitled',
      overview: (json['overview'] as String?) ?? '',
      releaseDate: (json['release_date'] as String?) ?? '',
      rating: (json['vote_average'] as num?)?.toDouble() ?? 0,
      posterPath: json['poster_path'] as String?,
    );
  }
}