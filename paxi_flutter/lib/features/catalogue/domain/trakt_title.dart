class TraktTitle {
  const TraktTitle({
    required this.id,
    required this.title,
    required this.mediaType,
    this.year,
    this.overview,
    this.rating,
    this.runtimeMinutes,
    this.posterUrl,
    this.backdropUrl,
    this.genres = const [],
    this.imdbId,
  });

  final String id;
  final String title;
  final String mediaType;
  final int? year;
  final String? overview;
  final double? rating;
  final int? runtimeMinutes;
  final String? posterUrl;
  final String? backdropUrl;
  final List<String> genres;
  final String? imdbId;

  bool get isShow => mediaType == 'show';
  String get mediaLabel => isShow ? 'TV SHOW' : 'MOVIE';

  factory TraktTitle.fromApi(
    Map<String, dynamic> map, {
    required String mediaType,
  }) {
    final title = map['title'];
    final ids = map['ids'];
    final imageMap = map['images'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('Trakt title is missing its title.');
    }
    if (ids is! Map) {
      throw const FormatException('Trakt title is missing its identifiers.');
    }

    final traktId = ids['trakt'];
    if (traktId == null) {
      throw const FormatException('Trakt title is missing its Trakt ID.');
    }

    final images = imageMap is Map
        ? Map<String, dynamic>.from(imageMap)
        : <String, dynamic>{};
    final genres = map['genres'];

    return TraktTitle(
      id: '${mediaType}_$traktId',
      title: title.trim(),
      mediaType: mediaType,
      year: _asInt(map['year']),
      overview: _asString(map['overview']),
      rating: _asDouble(map['rating']),
      runtimeMinutes: _asInt(map['runtime']),
      posterUrl: _firstImage(images['poster']),
      backdropUrl:
          _firstImage(images['fanart']) ?? _firstImage(images['banner']),
      genres: genres is List
          ? genres
                .whereType<String>()
                .map((value) => value.trim())
                .where((value) => value.isNotEmpty)
                .toList(growable: false)
          : const [],
      imdbId: ids['imdb'] is String ? ids['imdb'] as String : null,
    );
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static String? _asString(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }

  static String? _firstImage(dynamic value) {
    final candidate = value is List && value.isNotEmpty ? value.first : value;
    if (candidate is! String || candidate.trim().isEmpty) return null;
    final raw = candidate.trim();
    final uri = Uri.tryParse(raw.startsWith('//') ? 'https:$raw' : raw);
    if (uri == null) return null;
    if (uri.hasScheme) {
      return uri.scheme == 'https' && uri.host.isNotEmpty
          ? uri.toString()
          : null;
    }
    // Trakt image values may be returned without a URL scheme.
    final httpsUri = Uri.tryParse('https://$raw');
    return httpsUri != null && httpsUri.host.isNotEmpty
        ? httpsUri.toString()
        : null;
  }
}
