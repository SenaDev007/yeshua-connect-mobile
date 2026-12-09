/// ⭐ V2.29.4 — CONNEXION STAFF D'UN ESPACE BACK-OFFICE (natif).
///
/// Copie de la page de connexion de chaque espace web (même champs :
/// nom OU email + mot de passe ; mêmes messages d'erreur ; même
/// redirection après succès vers le tableau de bord de l'espace).
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/api/api_client.dart';
import '../core/espaces.dart';
import '../core/session_backoffice.dart';
import 'shell_backoffice_screen.dart';

class ConnexionBackofficeScreen extends StatefulWidget {
  final Espace espace;

  const ConnexionBackofficeScreen({super.key, required this.espace});

  @override
  State<ConnexionBackofficeScreen> createState() =>
      _ConnexionBackofficeScreenState();
}

class _ConnexionBackofficeScreenState extends State<ConnexionBackofficeScreen> {
  final _nomCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _charge = false;
  String? _erreur;

  @override
  void dispose() {
    _nomCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _connecter() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final session = await AuthBackoffice.instance
          .connexion(widget.espace, _nomCtrl.text, _passwordCtrl.text);
      if (!mounted) return;
      // Comme le web : la connexion réussie ouvre le tableau de bord de
      // l'espace (start_url des PWA staff).
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => ShellBackofficeScreen(
            espace: widget.espace, session: session),
      ));
    } on ApiException catch (e) {
      setState(() {
        _erreur = e.message;
        _charge = false;
      });
    } catch (_) {
      setState(() {
        _erreur = 'Connexion impossible — vérifiez votre connexion internet.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.nuit,
      appBar: AppBar(
        backgroundColor: AppColors.nuit,
        foregroundColor: AppColors.orPastel,
        title: Text('Connexion — ${widget.espace.titre}'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Médaillon de l'espace (même hiérarchie que les cartes
                  // de l'écran Espaces : médaillon + halo or).
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: AppColors.nuitRoyale),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: AppColors.or.withValues(alpha: 0.55)),
                      ),
                      child: Icon(widget.espace.icone,
                          size: 30, color: AppColors.orPastel),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.espace.titre,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.espace.sousDomaine,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.orPastel,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 26),
                  TextFormField(
                    controller: _nomCtrl,
                    autofillHints: const [AutofillHints.username],
                    style: const TextStyle(color: Colors.white),
                    textInputAction: TextInputAction.next,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Nom requis' : null,
                    decoration: InputDecoration(
                      labelText: 'Nom ou email',
                      labelStyle:
                          const TextStyle(color: AppColors.orPastel),
                      prefixIcon: const Icon(Icons.person_outline,
                          color: AppColors.orPastel),
                      filled: true,
                      fillColor: AppColors.pourpre,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    style: const TextStyle(color: Colors.white),
                    onFieldSubmitted: (_) => _connecter(),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Mot de passe requis'
                        : null,
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      labelStyle:
                          const TextStyle(color: AppColors.orPastel),
                      prefixIcon: const Icon(Icons.lock_outline,
                          color: AppColors.orPastel),
                      filled: true,
                      fillColor: AppColors.pourpre,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  if (_erreur != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.flamme.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                            color: AppColors.flamme.withValues(alpha: 0.5)),
                      ),
                      child: Text(_erreur!,
                          style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFFDBA74),
                              height: 1.45)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _charge ? null : _connecter,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.or,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13)),
                    ),
                    child: _charge
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.2, color: Colors.white))
                        : const Text('Se connecter',
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Accès réservé aux responsables autorisés. La session '
                    'reste ouverte jusqu\'à votre déconnexion — '
                    'exactement comme sur le site.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.encreEteinte,
                        height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
