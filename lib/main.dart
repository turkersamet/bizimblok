import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/logging/app_error_reporter.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = AppErrorReporter.recordFlutterError;
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppErrorReporter.recordError(error, stack, source: 'platform');
    return true;
  };

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    ProviderScope(
      observers: <ProviderObserver>[AppProviderObserver()],
      child: const BizimBlokApp(),
    ),
  );
}
