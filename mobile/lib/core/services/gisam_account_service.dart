import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'api_service.dart';
import '../config/oauth_config.dart';

class GisamAccount {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String role;

  bool get isAdmin => role == 'administrador';

  const GisamAccount({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.role = 'usuario_regular',
  });

  factory GisamAccount.fromJson(Map<String, dynamic> json) {
    final uid = json['id'];
    final displayName = json['display_name'];
    final email = json['email'];
    final photoUrl = json['photo_url'];
    if (uid is! String || displayName is! String || email is! String) {
      throw const FormatException('El perfil de cuenta no es válido.');
    }
    return GisamAccount(
      uid: uid,
      displayName: displayName,
      email: email,
      photoUrl: photoUrl is String ? photoUrl : null,
      role:
          json['role'] == 'administrador' ? 'administrador' : 'usuario_regular',
    );
  }
}

class GisamEmailVerificationRequired implements Exception {
  const GisamEmailVerificationRequired();

  @override
  String toString() =>
      'Te enviamos un enlace de verificación al correo administrador. '
      'Verifícalo y vuelve a iniciar sesión para activar el panel.';
}

/// Firebase Authentication is the identity provider.
/// GISAM's API/Supabase account id remains the stable application identifier.
class GisamAccountService {
  static const _googleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const _googleIosClientId =
      String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const _googleServerClientId = GisamOAuthConfig.googleServerClientId;

  final ApiService _api;
  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  GisamAccount? _currentAccount;

  GisamAccountService({
    ApiService? api,
    FirebaseAuth? firebaseAuth,
  })  : _api = api ?? ApiService(),
        _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
        _googleSignIn = GoogleSignIn.instance;

  /// Must be awaited once during app startup, before constructing auth UI.
  static Future<void> initializeGoogleSignIn() async {
    await GoogleSignIn.instance.initialize(
      clientId: kIsWeb
          ? (_googleWebClientId.isEmpty ? null : _googleWebClientId)
          : defaultTargetPlatform == TargetPlatform.iOS
              ? (_googleIosClientId.isEmpty ? null : _googleIosClientId)
              : null,
      // On Android, let google_sign_in_android read default_web_client_id
      // generated from google-services.json. The old hard-coded ID no longer
      // matches that Firebase configuration.
      serverClientId: defaultTargetPlatform == TargetPlatform.android ||
              _googleServerClientId.isEmpty
          ? null
          : _googleServerClientId,
    );
  }

  GisamAccount? get currentAccount => _currentAccount;

  static const _bootstrapAdminEmail =
      'madelinesamanthazumbasoriano@gmail.com';

  Future<void> _ensureAdminEmailVerified(User firebaseUser) async {
    final email = firebaseUser.email?.trim().toLowerCase();
    if (email != _bootstrapAdminEmail) return;

    await firebaseUser.reload();
    final refreshedUser = _firebaseAuth.currentUser ?? firebaseUser;
    if (refreshedUser.emailVerified) return;

    await refreshedUser.sendEmailVerification();
    throw const GisamEmailVerificationRequired();
  }

  bool get googleSignInConfigured => _googleServerClientId.isNotEmpty;

  Future<GisamAccount?> restoreSession() async {
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) {
      await _api.clearSession();
      _currentAccount = null;
      return null;
    }

    await _ensureAdminEmailVerified(firebaseUser);
    final idToken = await firebaseUser.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw const FormatException('Firebase no devolvió un token de sesión.');
    }
    final user = await _api.loginWithFirebase(
      idToken: idToken,
      displayName: firebaseUser.displayName,
    );
    return _currentAccount = GisamAccount.fromJson(user);
  }

  Future<GisamAccount> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    UserCredential credential;
    var createdDuringRegistration = false;

    try {
      credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      createdDuringRegistration = true;
    } on FirebaseAuthException catch (error) {
      if (error.code != 'email-already-in-use') rethrow;

      // A previous attempt may have created the Firebase identity but failed
      // before the GISAM profile was synchronized. Authenticate that same
      // identity and retry the idempotent backend exchange instead of leaving
      // the user trapped on "email already in use".
      credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    }

    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw StateError('Firebase no devolvió la cuenta de registro.');
    }

    if (createdDuringRegistration) {
      await firebaseUser.updateDisplayName(displayName.trim());
      await firebaseUser.reload();
    }

    await _ensureAdminEmailVerified(firebaseUser);
    final idToken = await _firebaseAuth.currentUser?.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw StateError('No se pudo obtener la sesión de Firebase.');
    }

    try {
      final user = await _api.loginWithFirebase(
        idToken: idToken,
        displayName: displayName.trim(),
        // This proves ownership of an existing GISAM password account when
        // linking it. The server verifies the legacy scrypt hash, never stores
        // or logs this plaintext value.
        legacyPassword: password,
      );
      return _currentAccount = GisamAccount.fromJson(user);
    } on ApiException catch (error) {
      // A definitive conflict means this newly-created Firebase identity
      // cannot yet be linked to the legacy GISAM account. Keep the Firebase
      // identity so a retry can reconcile it; never delete an account to
      // resolve a cross-service conflict.
      if (createdDuringRegistration && error.statusCode == 409) {
        await _firebaseAuth.signOut();
        await _api.clearSession();
      }
      rethrow;
    }
  }

  Future<GisamAccount> signInWithPassword({
    required String email,
    required String password,
  }) async {
    UserCredential credential;
    var createdDuringMigration = false;

    try {
      credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (authError) {
      // Existing GISAM users predate Firebase Auth. Before creating a Firebase
      // identity, prove their old password against the legacy scrypt hash.
      if (authError.code != 'user-not-found' &&
          authError.code != 'invalid-credential') {
        rethrow;
      }

      try {
        await _api.verifyLegacyCredentials(
          email: email,
          password: password,
        );
      } on ApiException catch (error) {
        if (error.statusCode == 401) throw authError;
        rethrow;
      }

      try {
        credential = await _firebaseAuth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        createdDuringMigration = true;
      } on FirebaseAuthException {
        // A Firebase identity may have been created by another device after
        // the first sign-in attempt. Keep the original sign-in error.
        throw authError;
      }
    }

    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw StateError('Firebase no devolvió la cuenta autenticada.');
    }
    final idToken = await firebaseUser.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw StateError('No se pudo obtener la sesión de Firebase.');
    }

    try {
      final user = await _api.loginWithFirebase(
        idToken: idToken,
        displayName: firebaseUser.displayName,
        // The backend verifies this against the old hash before linking.
        legacyPassword: password,
      );
      return _currentAccount = GisamAccount.fromJson(user);
    } on ApiException catch (error) {
      // Preserve any Firebase identity created during migration so the user
      // can retry or reconcile it without losing the identity.
      if (createdDuringMigration && error.statusCode == 409) {
        // Preserve Firebase identities even when profile reconciliation
        // needs intervention; deleting here could strand the user's account.
        await _firebaseAuth.signOut();
        await _api.clearSession();
      }
      rethrow;
    }
  }

  Future<GisamAccount> signInWithGoogle() async {
    if (!googleSignInConfigured) {
      throw StateError(
        'El acceso con Google no está configurado. Usa correo y contraseña.',
      );
    }

    UserCredential credential;
    String? googleDisplayName;

    if (kIsWeb) {
      credential = await _firebaseAuth.signInWithPopup(GoogleAuthProvider());
    } else {
      final googleUser = await _googleSignIn.authenticate();
      googleDisplayName = googleUser.displayName;
      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError(
          'Google no devolvió un token de identidad. Revisa la configuración OAuth.',
        );
      }

      // Firebase only needs the OpenID Connect ID token. Access-token
      // authorization is separate and is not needed for Firebase login.
      final firebaseCredential = GoogleAuthProvider.credential(
        idToken: idToken,
      );
      credential = await _firebaseAuth.signInWithCredential(firebaseCredential);
    }

    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw StateError('Firebase no devolvió la cuenta de Google.');
    }

    final idToken = await firebaseUser.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw StateError('No se pudo obtener la sesión de Firebase.');
    }
    final user = await _api.loginWithFirebase(
      idToken: idToken,
      displayName: firebaseUser.displayName ?? googleDisplayName,
    );
    return _currentAccount = GisamAccount.fromJson(user);
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) {
      throw ArgumentError('Ingresa tu correo electrónico.');
    }
    await _firebaseAuth.sendPasswordResetEmail(email: normalizedEmail);
  }

  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
      await _googleSignIn.signOut();
    } finally {
      await _api.clearSession();
      _currentAccount = null;
    }
  }
}
