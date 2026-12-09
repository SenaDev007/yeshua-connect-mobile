/// ⭐ V2.29.4 — SESSION STAFF DES ESPACES BACK-OFFICE (natif Flutter).
///
/// Reproduit EXACTEMENT le modèle de session du web
/// (src/lib/staff-space/session.ts + src/lib/auth.ts) :
///  · une connexion PAR ESPACE (nom OU email + mot de passe) via la route
///    de connexion officielle de cet espace — `POST /admin/api/login`,
///    `POST /secretariat/api/login`, `POST /tresorerie/api/login` ;
///  · le serveur pose le cookie signé « admin_session » (payload
///    `admin:<userId>:<role>`, 8 h) — sur le web il est HOST-SCOPED :
///    chaque espace exige SA connexion. Le mobile reproduit cette
///    indépendance : chaque espace possède SA session persistée ;
///  · les rôles autorisés diffèrent par espace (SECRETARY, TREASURER,
///    SUPER_ADMIN…) — la validation finale reste côté serveur.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/api/api_client.dart';
import 'espaces.dart';

/// Session ouverte dans UN espace : qui, quel rôle.
class SessionStaff {
  final Espace espace;
  final String userId;
  final String nom;
  final String role;

  const SessionStaff({
    required this.espace,
    required this.userId,
    required this.nom,
    required this.role,
  });

  bool get estSuperAdmin => role == 'SUPER_ADMIN';

  Map<String, dynamic> toJson() => {
        'espace': espace.name,
        'userId': userId,
        'nom': nom,
        'role': role,
      };

  static SessionStaff? fromJson(Map<String, dynamic> j) {
    final espace = Espace.values.where((e) => e.name == j['espace']).toList();
    if (espace.isEmpty || (j['userId'] as String?)!.isEmpty) return null;
    return SessionStaff(
      espace: espace.first,
      userId: j['userId'] as String,
      nom: (j['nom'] as String?) ?? '',
      role: (j['role'] as String?) ?? '',
    );
  }
}

/// État d'authentification des trois espaces (indépendants comme sur le
/// web). Notifié aux shells pour l'affichage et la déconnexion.
class AuthBackoffice extends ChangeNotifier {
  AuthBackoffice._();
  static final AuthBackoffice instance = AuthBackoffice._();

  static const _clePrefs = 'yc_backoffice_sessions';

  final Map<Espace, SessionStaff?> _sessions = {
    for (final e in Espace.values) e: null,
  };

  /// Session ouverte pour [espace] (null si aucune).
  SessionStaff? sessionDe(Espace espace) => _sessions[espace];

  /// Charge les sessions persistées au démarrage (comme les cookies
  /// persistants du WebView web — la session reste ouverte 8 h côté
  /// serveur ; ici on la réaffiche et le serveur la revalide à chaque
  /// appel via le cookie renvoyé par la connexion).
  Future<void> restaurer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(_clePrefs);
      if (brut == null) return;
      final liste = (jsonDecode(brut) as List)
          .map((j) => SessionStaff.fromJson(Map<String, dynamic>.from(j)))
          .whereType<SessionStaff>();
      for (final s in liste) {
        _sessions[s.espace] = s;
      }
      notifyListeners();
    } catch (_) {
      // Sessions illisibles → aucune restaurée (l'utilisateur se reconnecte).
    }
  }

  /// Connexion dans [espace] — route officielle du web, mêmes champs
  /// (`name` + `password`), même réponse (`success, userId, name, role`).
  ///
  /// Le cookie `admin_session` posé par la réponse est stocké dans le
  /// PersistCookieJar du client API pour l'hôte qui a servi la requête —
  /// tous les appels de l'espace partiront vers le MÊME hôte (mémoire
  /// par chemin du pool) et présenteront ce cookie, exactement comme le
  /// navigateur web.
  Future<SessionStaff> connexion(Espace espace, String nom, String password,
      {String? emailInitial}) async {
    final identifiant =
        (nom.trim().isNotEmpty ? nom.trim() : emailInitial?.trim() ?? '');
    if (identifiant.isEmpty || password.isEmpty) {
      throw const ApiException('Nom et mot de passe requis', 400, false);
    }
    final data = await ApiClient.instance.postJson(
      '${espace.prefixeApi}/api/login',
      body: {'name': identifiant, 'password': password},
    );
    if (data is! Map || data['success'] != true) {
      throw const ApiException(
          'Connexion refusée par le serveur.', 401, false);
    }
    final role = (data['role'] as String?) ?? '';
    final session = SessionStaff(
      espace: espace,
      userId: (data['userId'] as String?) ?? '',
      nom: (data['name'] as String?) ?? identifiant,
      role: role,
    );
    if (!espace.rolesAutorises.contains(role)) {
      throw ApiException(
        'Ce compte ($role) n\'a pas accès à l\'espace '
        '${espace.titre} — connectez-vous depuis l\'espace correspondant.',
        403,
        false,
      );
    }
    _sessions[espace] = session;
    await _persister();
    notifyListeners();
    return session;
  }

  /// Ferme la session de [espace] (route logout du web + purge locale).
  Future<void> deconnexion(Espace espace) async {
    try {
      await ApiClient.instance
          .postJson('${espace.prefixeApi}/api/logout', body: {});
    } catch (_) {
      // Déconnexion locale même si le serveur est injoignable.
    }
    _sessions[espace] = null;
    await _persister();
    notifyListeners();
  }

  Future<void> _persister() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final liste =
          _sessions.values.whereType<SessionStaff>().map((s) => s.toJson()).toList();
      await prefs.setString(_clePrefs, jsonEncode(liste));
    } catch (_) {/* en mémoire uniquement */}
  }
}
