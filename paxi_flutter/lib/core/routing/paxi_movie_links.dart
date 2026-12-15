/// PAXI app links for published movie details.
///
/// The custom scheme is registered on Android and iOS. Links open the app
/// directly when PAXI Movie is installed; a public HTTPS fallback can be
/// added once the product has a verified public domain.
Uri buildPaxiMovieShareUri(String slug) {
  final normalizedSlug = slug.trim();
  if (normalizedSlug.isEmpty) {
    throw ArgumentError.value(slug, 'slug', 'must not be empty');
  }

  return Uri(
    scheme: 'paxi',
    host: 'open',
    pathSegments: <String>['movie', normalizedSlug],
  );
}
