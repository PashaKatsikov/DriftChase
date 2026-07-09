/// Parsed reply from the remote endpoint.
///
/// The over-the-wire schema is `{ ok, url, expires, message }`. The
/// fields are renamed inside Dart for readability, but the raw JSON
/// keys are mapped verbatim so the backend contract stays intact.
class RemoteVerdict {
  const RemoteVerdict({
    required this.approved,
    this.destination,
    this.diagnostic,
    this.expiresAt,
  });

  /// Backend `ok` — true means load [destination] in the WebView.
  final bool approved;

  /// Backend `url` — content URL for the WebView.
  final String? destination;

  /// Backend `message` — debug note (e.g. "organic", "no match").
  final String? diagnostic;

  /// Backend `expires` — unix seconds after which [destination] must
  /// be re-fetched from the endpoint.
  final int? expiresAt;

  factory RemoteVerdict.fromJson(Map<String, dynamic> raw) {
    return RemoteVerdict(
      approved: raw['ok'] as bool? ?? false,
      destination: raw['url'] as String?,
      diagnostic: raw['message'] as String?,
      expiresAt: raw['expires'] as int?,
    );
  }

  factory RemoteVerdict.rejected(String note) =>
      RemoteVerdict(approved: false, diagnostic: note);

  bool get hasDestination =>
      destination != null && destination!.isNotEmpty;
}
