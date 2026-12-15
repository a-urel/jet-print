// Chrome stand-in for the library's `LateFontTestBinding`. The web test
// compiler cannot read a file outside this package, and on Chrome the font
// notification arrives after the teardown checks, so there is nothing to do.

/// Does nothing on the web; see the file comment.
class LateFontTestBinding {
  /// Leaves the framework's own binding in place.
  static void install() {}
}
