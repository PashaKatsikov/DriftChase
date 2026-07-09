/// Which experience this install was pinned to on its first successful
/// remote query.
///
/// * [content] — user was routed to the WebView (paid attribution).
/// * [arcade] — user was routed to the native drift game (organic).
/// * [pristine] — first launch, remote endpoint has not yet answered.
enum BootMode {
  content,
  arcade,
  pristine;

  static BootMode fromStorage(String? raw) {
    switch (raw) {
      case 'content':
        return BootMode.content;
      case 'arcade':
        return BootMode.arcade;
      default:
        return BootMode.pristine;
    }
  }

  String toStorage() => name;
}
