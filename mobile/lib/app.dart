import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/gisam_controller.dart';
import 'core/services/gisam_account_service.dart';
import 'core/services/gisam_economy.dart';
import 'core/services/gisam_messaging_service.dart';
import 'core/theme.dart';
import 'features/navigation/gisam_shell.dart';
import 'features/profile/account_access_page.dart';

class GisamApp extends StatefulWidget {
  const GisamApp({super.key});

  @override
  State<GisamApp> createState() => _GisamAppState();
}

class _GisamAppState extends State<GisamApp> {
  final controller = GisamController();
  final economy = GisamEconomy(cloudEnabled: true);
  final accounts = GisamAccountService();
  final navigatorKey = GlobalKey<NavigatorState>();
  ThemeMode _themeMode = ThemeMode.light;
  GisamAccount? _account;
  String? _accountError;
  StreamSubscription<RemoteMessage>? _foregroundMessageSubscription;

  @override
  void initState() {
    super.initState();
    _foregroundMessageSubscription =
        GisamMessagingService.instance.foregroundMessages.listen(
      _showForegroundMessage,
    );
    _loadThemeMode();
    _initialize();
  }

  void _showForegroundMessage(RemoteMessage message) {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    final notification = message.notification;
    final title = notification?.title ??
        (message.data['title'] is String
            ? message.data['title'] as String
            : 'GISAM');
    final body = notification?.body ??
        (message.data['body'] is String
            ? message.data['body'] as String
            : '');

    if (body.isEmpty && notification?.title == null) return;

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (body.isNotEmpty) Text(body),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  @override
  void dispose() {
    _foregroundMessageSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      _account = await accounts.restoreSession();
      final userId = _account?.uid ?? 'guest';
      await economy.loadForUser(userId);
      await controller.init(initialUserId: _account?.uid);
    } catch (error) {
      _accountError = error.toString();
      if (_account == null) {
        await economy.loadForUser('guest');
        await controller.init();
      } else {
        await controller.init(initialUserId: _account!.uid);
      }
    }
    if (mounted) setState(() {});
  }

  Future<GisamAccount> _signIn() async {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      throw StateError('No se pudo abrir la pantalla de cuenta.');
    }
    final account = await navigator.push<GisamAccount>(
      MaterialPageRoute(
        builder: (_) => AccountAccessPage(accounts: accounts),
      ),
    );
    if (account == null) {
      throw StateError('Inicio de sesión cancelado.');
    }
    if (mounted) {
      setState(() {
        _account = account;
        _accountError = null;
      });
    }
    await economy.loadForUser(account.uid);
    await controller.useUser(account.uid);
    return account;
  }

  Future<void> _signOut() async {
    try {
      await accounts.signOut();
    } finally {
      if (mounted) setState(() => _account = null);
      await economy.loadForUser('guest');
      await controller.useUser('usuario_demo');
    }
  }

  Future<void> _loadThemeMode() async {
    final preferences = await SharedPreferences.getInstance();
    final migrated = preferences.getBool('gisam_visual_redesign_migrated') ?? false;
    if (!migrated) {
      await preferences.setString('theme_mode', 'light');
      await preferences.setBool('gisam_visual_redesign_migrated', true);
    }
    final savedMode = preferences.getString('theme_mode');
    final legacyMode = preferences.getBool('use_dark_theme');
    final themeMode = switch (savedMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => legacyMode == null
          ? ThemeMode.light
          : legacyMode
              ? ThemeMode.dark
              : ThemeMode.light,
    };
    if (mounted) {
      setState(() => _themeMode = themeMode);
    }
  }

  Future<void> _setThemeMode(ThemeMode value) async {
    setState(() => _themeMode = value);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('theme_mode', value.name);
    await preferences.remove('use_dark_theme');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([controller, economy]),
      builder: (_, __) => MaterialApp(
        navigatorKey: navigatorKey,
        title: 'GISAM',
        debugShowCheckedModeBanner: false,
        theme: GisamTheme.light(),
        darkTheme: GisamTheme.dark(),
        themeMode: _themeMode,
        home: GisamShell(
          controller: controller,
          economy: economy,
          account: _account,
          accountError: _accountError,
          onSignIn: _signIn,
          onSignOut: _signOut,
          themeMode: _themeMode,
          onThemeModeChanged: _setThemeMode,
          backgroundAsset: economy.activeBackground,
        ),
      ),
    );
  }
}
