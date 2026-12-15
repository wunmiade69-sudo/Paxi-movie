class Movie {
  const Movie({
    required this.id,
    required this.title,
    required this.slug,
    required this.isPremium,
    required this.isFeatured,
    this.description,
    this.year,
    this.durationSeconds,
    this.rating,
    this.language,
    this.country,
    this.posterUrl,
    this.backdropUrl,
    this.posterAssetId,
    this.backdropAssetId,
    this.downloadAssetId,
    this.previewAssetId,
    this.downloadPriceKobo = 0,
    this.downloadCurrency = 'NGN',
  });

  final String id;
  final String title;
  final String slug;
  final String? description;
  final int? year;
  final int? durationSeconds;
  final double? rating;
  final String? language;
  final String? country;
  final bool isPremium;
  final bool isFeatured;
  final String? posterUrl;
  final String? backdropUrl;
  final String? posterAssetId;
  final String? backdropAssetId;
  final String? downloadAssetId;
  final String? previewAssetId;
  final int downloadPriceKobo;
  final String downloadCurrency;

  bool get requiresPremium => isPremium || downloadPriceKobo > 0;
  String get accessLabel => requiresPremium ? 'Premium' : 'Free';
  bool get hasDownloadAsset =>
      downloadAssetId != null && downloadAssetId!.isNotEmpty;

  factory Movie.fromMap(Map<String, dynamic> map) {
    return Movie(
      id: _requiredString(map, 'id'),
      title: _requiredString(map, 'title'),
      slug: _requiredString(map, 'slug'),
      description: map['description'] as String?,
      year: _asInt(map['year']),
      durationSeconds: _asInt(map['duration_seconds']),
      rating: _asDouble(map['rating']),
      language: map['language'] as String?,
      country: map['country'] as String?,
      isPremium: map['is_premium'] == true,
      isFeatured: map['is_featured'] == true,
      posterUrl: _safeHttpsUrl(map['poster_url']),
      backdropUrl: _safeHttpsUrl(map['backdrop_url']),
      posterAssetId: map['poster_asset_id'] as String?,
      backdropAssetId: map['backdrop_asset_id'] as String?,
      downloadAssetId: map['download_asset_id'] as String?,
      previewAssetId: map['preview_asset_id'] as String?,
      downloadPriceKobo: _asInt(map['download_price_kobo']) ?? 0,
      downloadCurrency: map['download_currency'] as String? ?? 'NGN',
    );
  }

  static String _requiredString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
    throw FormatException('Movie record is missing a valid $key.');
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double? _asDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static String? _safeHttpsUrl(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri.toString();
  }
}
