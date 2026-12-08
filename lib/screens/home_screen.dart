import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart' show coral, ink, leaf;
import '../models/movie.dart';
import '../services/tmdb_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _apiKeyPreference = 'tmdb_api_key';
  final _queryController = TextEditingController();
  String? _apiKey = const String.fromEnvironment('TMDB_API_KEY');
  Movie? _likedMovie;
  List<Movie> _searchResults = [];
  List<Movie> _recommendations = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  bool _hasRecommendations = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadApiKey();
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _loadApiKey() async {
    if (_apiKey?.isNotEmpty == true) return;
    final preferences = await SharedPreferences.getInstance();
    final savedKey = preferences.getString(_apiKeyPreference);
    if (mounted && savedKey != null) {
      setState(() => _apiKey = savedKey);
    }
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) {
      setState(() => _errorMessage = 'Enter a movie title to get started.');
      return;
    }
    if (_apiKey?.isNotEmpty != true) {
      await _showApiKeySheet();
      if (_apiKey?.isNotEmpty != true) return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _searchResults = [];
      _recommendations = [];
      _likedMovie = null;
      _hasSearched = true;
      _hasRecommendations = false;
    });
    try {
      final movies = await _findMovies(query);
      if (!mounted) return;
      setState(() {
        _searchResults = movies.take(8).toList();
        _isLoading = false;
        if (movies.isEmpty) {
          _errorMessage = 'No movies found. Try another title.';
        }
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = _errorText(error);
      });
    }
  }

  Future<void> _loadRecommendations(Movie movie) async {
    setState(() {
      _likedMovie = movie;
      _searchResults = [];
      _recommendations = [];
      _isLoading = true;
      _hasRecommendations = true;
      _errorMessage = null;
    });
    try {
      final movies = await _findSimilar(movie.id);
      if (!mounted) return;
      setState(() {
        _recommendations = movies.take(12).toList();
        _isLoading = false;
        if (movies.isEmpty) {
          _errorMessage = 'No similar movies came back for this title.';
        }
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = _errorText(error);
      });
    }
  }

  String _errorText(Exception error) {
    if (error is TmdbException) return error.message;
    return 'Could not reach the movie service. Check your connection and try again.';
  }

  Future<List<Movie>> _findMovies(String query) async {
    final service = TmdbService(apiKey: _apiKey!);
    try {
      return await service.searchMovies(query);
    } finally {
      service.close();
    }
  }

  Future<List<Movie>> _findSimilar(int movieId) async {
    final service = TmdbService(apiKey: _apiKey!);
    try {
      return await service.similarMovies(movieId);
    } finally {
      service.close();
    }
  }

  Future<void> _showApiKeySheet() async {
    final key = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ApiKeySheet(initialKey: _apiKey),
    );
    if (key == null || key.isEmpty || !mounted) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_apiKeyPreference, key);
    setState(() => _apiKey = key);
  }

  Future<void> _clearResults() async {
    setState(() {
      _hasSearched = false;
      _hasRecommendations = false;
      _searchResults = [];
      _recommendations = [];
      _likedMovie = null;
      _errorMessage = null;
      _queryController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 22,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.movie_creation_outlined, color: leaf, size: 20),
            ),
            const SizedBox(width: 10),
            const Text(
              'next reel',
              style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'TMDB API key settings',
            onPressed: _showApiKeySheet,
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
              sliver: SliverList.list(
                children: [
                  _intro(context),
                  const SizedBox(height: 24),
                  _searchInput(),
                  if (_apiKey?.isNotEmpty != true) ...[
                    const SizedBox(height: 14),
                    _connectionPrompt(),
                  ],
                  if (_isLoading) ...[
                    const SizedBox(height: 30),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 12),
                    const Center(child: Text('Looking through the film shelves…')),
                  ],
                  if (_errorMessage != null && !_isLoading) ...[
                    const SizedBox(height: 20),
                    _messageBanner(_errorMessage!, isError: true),
                  ],
                  if (_searchResults.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _sectionHeading('Which movie did you love?', 'PICK A MATCH'),
                    const SizedBox(height: 12),
                    for (final movie in _searchResults)
                      _SearchResultTile(
                        movie: movie,
                        onTap: () => _loadRecommendations(movie),
                      ),
                  ],
                  if (_hasRecommendations && _likedMovie != null) ...[
                    const SizedBox(height: 24),
                    _sourceMovie(_likedMovie!),
                    const SizedBox(height: 26),
                    _sectionHeading('Your next watches', 'BASED ON YOUR PICK'),
                    const SizedBox(height: 12),
                    if (_recommendations.isEmpty && !_isLoading && _errorMessage == null)
                      _messageBanner('No recommendations found for this movie.'),
                    for (final movie in _recommendations)
                      _RecommendationTile(movie: movie),
                  ],
                  if (!_hasSearched && !_hasRecommendations) ...[
                    const SizedBox(height: 32),
                    _howItWorks(),
                  ],
                  if ((_hasSearched || _hasRecommendations) && !_isLoading) ...[
                    const SizedBox(height: 18),
                    Center(
                      child: TextButton.icon(
                        onPressed: _clearResults,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Try another movie'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const Center(
                    child: Text(
                      'USES THE TMDB API. NOT ENDORSED OR CERTIFIED BY TMDB.',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 0,
                        color: Color(0xFF87928A),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: leaf.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'YOUR PERSONAL MOVIE SCOUT',
            style: TextStyle(
              color: ink,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'One good movie\nleads to another.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 10),
        const Text(
          'Tell us a film you loved. We’ll find your next movie night.',
          style: TextStyle(fontSize: 15, height: 1.45, color: Color(0xFF58675F)),
        ),
      ],
    );
  }

  Widget _searchInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'A movie you loved',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _queryController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: const InputDecoration(
                  hintText: 'e.g. The Grand Budapest Hotel',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 54,
              width: 56,
              child: FilledButton(
                onPressed: _isLoading ? null : _search,
                style: FilledButton.styleFrom(
                  backgroundColor: coral,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _connectionPrompt() {
    return Material(
      color: const Color(0xFFE8ECE3),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: _showApiKeySheet,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.key_rounded, color: ink, size: 19),
              const SizedBox(width: 11),
              const Expanded(
                child: Text(
                  'Connect your free TMDB key to search movies.',
                  style: TextStyle(fontSize: 12, color: ink),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: ink),
            ],
          ),
        ),
      ),
    );
  }

  Widget _howItWorks() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFE8ECE3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: leaf,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.local_movies_outlined, color: ink),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Start with a favorite', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text(
                  'Search a title, choose the right film, and browse movies with a similar feel.',
                  style: TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF58675F)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(String title, String eyebrow) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            color: Color(0xFF748178),
            fontSize: 10,
            letterSpacing: 0,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
      ],
    );
  }

  Widget _sourceMovie(Movie movie) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE8ECE3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.favorite_rounded, color: coral, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Because you liked ${movie.title}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, color: ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageBanner(String message, {bool isError = false}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFEAE4) : const Color(0xFFE8ECE3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: const TextStyle(color: ink)),
    );
  }
}

class _ApiKeySheet extends StatefulWidget {
  const _ApiKeySheet({this.initialKey});

  final String? initialKey;

  @override
  State<_ApiKeySheet> createState() => _ApiKeySheetState();
}

class _ApiKeySheetState extends State<_ApiKeySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialKey);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        4,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 28,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Connect to TMDB', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Add your free TMDB API key to search movies and find similar titles.',
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _controller,
              autofocus: true,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'TMDB API key',
                hintText: 'Paste your API key',
                prefixIcon: Icon(Icons.key_rounded),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter your TMDB API key.'
                  : null,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    Navigator.pop(context, _controller.text.trim());
                  }
                },
                child: const Text('Save key'),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Get an API key at themoviedb.org/settings/api. Your key is stored on this device.',
              style: TextStyle(fontSize: 12, color: Color(0xFF68756E)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({required this.movie, required this.onTap});

  final Movie movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 3),
      leading: _Poster(movie: movie, width: 42, height: 60),
      title: Text(movie.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${movie.year}  ·  ${movie.rating.toStringAsFixed(1)} ★'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

class _RecommendationTile extends StatelessWidget {
  const _RecommendationTile({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE6E9E1)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Poster(movie: movie, width: 82, height: 116),
            const SizedBox(width: 13),
            Expanded(
              child: SizedBox(
                height: 116,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movie.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Text(movie.year, style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(width: 9),
                        const Icon(Icons.star_rounded, size: 15, color: coral),
                        const SizedBox(width: 2),
                        Text(
                          movie.rating > 0 ? movie.rating.toStringAsFixed(1) : 'NR',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Expanded(
                      child: Text(
                        movie.overview.isEmpty ? 'No synopsis available.' : movie.overview,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF58675F),
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.movie, required this.width, required this.height});

  final Movie movie;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final posterUrl = movie.posterUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: width,
        height: height,
        child: posterUrl == null
            ? const ColoredBox(
                color: Color(0xFFE8ECE3),
                child: Icon(Icons.local_movies_outlined, color: ink),
              )
            : Image.network(
                posterUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const ColoredBox(
                  color: Color(0xFFE8ECE3),
                  child: Icon(Icons.local_movies_outlined, color: ink),
                ),
              ),
      ),
    );
  }
}
