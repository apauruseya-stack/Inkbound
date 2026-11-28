/// This app targets Android. Apple TV / tvOS is always false.
bool get isAppleTv => false;

/// No-op on Android; always returns false.
Future<bool> resolveAppleTv() async => false;
