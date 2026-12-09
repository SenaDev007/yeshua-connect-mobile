/// ⭐ V2.29.4 — MODULE « COURRIER AU SERVITEUR » (natif, parité web).
///
/// Même source que /secretariat/courrier : GET /secretariat/api/courrier
/// → { destinataires, historique[{id, toEmail, toName, subject, status,
/// errorMessage, createdAt}], parametres { emailKongo, emailAfrika } }.
/// Le module web permet d'envoyer un courrier au serviteur choisi ; la
/// rédaction natif arrive dans la vague suivante — l'historique, les
/// paramètres et les destinataires sont déjà la parité exacte.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class CourrierSecretariatScreen extends StatefulWidget {
  const CourrierSecretariatScreen({super.key});

  @override
  State<CourrierSecretariatScreen> createState() =>
      _CourrierSecretariatScreenState();
}

class _CourrierSecretariatScreenState extends State<CourrierSecretariatScreen> {
  Map<String, dynamic>? _data;
  bool _charge = true;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final data = await ApiClient.instance.getJson('/secretariat/api/courrier');
      if (!mounted) return;
      setState(() {
        _data = data is Map ? Map<String, dynamic>.from(data) : null;
        _charge = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = e.message;
        _charge = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger le courrier.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final historique = (_data?['historique'] as List?) ?? const [];
    final parametres = (_data?['parametres'] as Map?) ?? const {};
    final destinataires = (_data?['destinataires'] as List?) ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Courrier au serviteur',
            sousTitre:
                'Courriers transmis aux serviteurs de Dieu depuis le '
                'secrétariat (30 derniers envois).'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else ...[
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Paramètres des destinataires',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                const SizedBox(height: 9),
                _ligneParam('Pasteur Kongo', parametres['emailKongo'] as String?),
                _ligneParam('Sœur Afrika', parametres['emailAfrika'] as String?),
                if (destinataires.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                      '${destinataires.length} destinataire(s) disponible(s) '
                      'dans le carnet du secrétariat.',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.encreMoyen)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Historique des envois',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                const SizedBox(height: 10),
                if (historique.isEmpty)
                  const BOVide('Aucun courrier envoyé pour le moment.')
                else
                  for (final h in historique)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: Row(
                        children: [
                          Icon(
                              '${h['status'] ?? ''}' == 'SENT'
                                  ? Icons.mark_email_read_outlined
                                  : Icons.mark_email_unread_outlined,
                              size: 17,
                              color: '${h['status'] ?? ''}' == 'SENT'
                                  ? const Color(0xFF15803D)
                                  : AppColors.flamme),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${h['subject'] ?? '—'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.encre)),
                                Text('${h['toName'] ?? '—'} · ${h['toEmail'] ?? '—'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.encreMoyen)),
                              ],
                            ),
                          ),
                          BOBadge('${h['status'] ?? '—'}',
                              fond: '${h['status'] ?? ''}' == 'SENT'
                                  ? const Color(0xFF15803D)
                                      .withValues(alpha: 0.12)
                                  : AppColors.flamme.withValues(alpha: 0.14),
                              texteCouleur: '${h['status'] ?? ''}' == 'SENT'
                                  ? const Color(0xFF166534)
                                  : AppColors.flammeFonce),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _ligneParam(String nom, String? email) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(nom,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.encre)),
          ),
          Expanded(
            child: Text(email?.isNotEmpty == true
                ? email!
                : 'non configuré',
                style: TextStyle(
                    fontSize: 12.5,
                    color: email?.isNotEmpty == true
                        ? AppColors.encreMoyen
                        : AppColors.encreEteinte)),
          ),
        ],
      ),
    );
  }
}
