import 'package:firebase_core/firebase_core.dart';
import 'core/services/gisam_messaging_service.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/services/gisam_account_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await GisamMessagingService.instance.initialize();
  await GisamAccountService.initializeGoogleSignIn();
  runApp(const GisamApp());
}
