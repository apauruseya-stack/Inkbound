import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// This app targets Android. Apple TV / tvOS is always false.
bool get isAppleTv => false;

/// No-op on Android; always returns false.
Future<bool> resolveAppleTv() async => false;
