/// Messages : lecture paginée (cursor `before`) + envoi + ⭐ V3.21
/// interactions COMPLÈTES (répondre, réagir, épingler, modifier, supprimer,
/// transférer, pièces jointes, notes vocales, votes de sondage) — miroir
/// exact des routes web `/messages/*`.
/// ⭐ V1.8 — HORS-LIGNE : la dernière page de messages de chaque
/// conversation est mise en cache (lecture sans internet — exigence
/// pasteur : « voir les anciennes discussions »). L'historique plus
/// ancien (pagination `before`) et les ENVOIS restent en ligne.
library;

import 'package:dio/dio.dart';

import '../../core/offline/cache_local.dart';
import '../api/api_client.dart';
// ⭐ V4.21 — import announcement_model.dart retiré : il ne servait qu'à
// MessageProgrammeModel (messagerie programmée supprimée).
import '../models/message_model.dart';

class MessagesRepository {
  final ApiClient _api = ApiClient.instance;

  MessagesRepository();

  /// Les [limit] messages les plus récents (ordre ancien → récent).
  /// Avec [before], charge les messages plus ANCIENS que ce message-cursor
  /// (« charger plus ancien » au scroll vers le haut).
  Future<List<MessageModel>> messages(
    String conversationId, {
    int limit = 50,
    String? before,
  }) async {
    final query = <String, dynamic>{'limit': limit};
    if (before != null) query['before'] = before;
    final chemin =
        '/api/yeshua-connect/conversations/$conversationId/messages';
    // ⭐ V1.8 — seule la PAGE RÉCENTE (sans curseur) est mise en cache :
    // c'est elle qui s'affiche à l'ouverture et que le polling rafraîchit.
    final data = before == null
        ? await CacheLocal.instance.getAvecCache(
            'messages-$conversationId',
            () => _api.getJson(chemin, queryParameters: query),
          )
        : await _api.getJson(chemin, queryParameters: query);
    final list = data is List ? data : const <dynamic>[];
    return list
        .map((m) => MessageModel.fromJson(Map<String, dynamic>.from(m as Map)))
        .toList();
  }

  /// Envoie un message — `userId` vient de la session serveur.
  /// [replyToId] : réponse à un message (rappel affiché au-dessus de la bulle).
  Future<MessageModel> envoyer(
    String conversationId,
    String content, {
    String? replyToId,
  }) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/conversations/$conversationId/messages',
      body: {
        'content': content,
        'type': 'TEXT',
        if (replyToId != null) 'replyToId': replyToId,
      },
    );
    if (data is Map) {
      return MessageModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException("Échec de l'envoi du message.");
  }

  /// ⭐ Partage d'un verset — même format que le web (V2.6) :
  /// `type: "VERSE"`, `content` = référence, `verseRef`/`verseText`.
  Future<MessageModel> envoyerVerset(
    String conversationId,
    String reference,
    String texte,
  ) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/conversations/$conversationId/messages',
      body: {
        'content': reference,
        'type': 'VERSE',
        'verseRef': reference,
        'verseText': texte,
      },
    );
    if (data is Map) {
      return MessageModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException("Échec du partage du verset.");
  }

  // ═══════════════════════════════════════════════════════════════════
  // ⭐ V3.21 — INTERACTIONS DE PARITÉ WEB (routes /messages/{id}/…)
  // ═══════════════════════════════════════════════════════════════════

  /// Réagit (emoji spirituel 🙏 ✋ ❤️ 📖 🔥 ⭐) — toggle côté serveur :
  /// re-cliquer le même emoji RETIRE ma réaction (même comportement web).
  Future<void> reagir(String messageId, String emoji) async {
    await _api.postJson(
      '/api/yeshua-connect/messages/$messageId/react',
      body: {'emoji': emoji},
    );
  }

  /// Épingle / désépingle un message (toggle persisté en base — panneau
  /// « Messages épinglés » du web et pastille dorée dans le fil).
  Future<void> epingler(String messageId) async {
    await _api.postJson(
      '/api/yeshua-connect/messages/$messageId/pin',
      body: {},
    );
  }

  /// Modifie le CONTENU de mon message (badge « modifié » + editedAt).
  Future<void> modifier(String messageId, String contenu) async {
    await _api.putJson(
      '/api/yeshua-connect/messages/$messageId/edit',
      body: {'content': contenu},
    );
  }

  /// Supprime un message — ⭐ V2.29.17 sémantique WhatsApp/Telegram (API web
  /// V4.66) : [pourToutLeMonde] true = pour tous (auteur ou modérateur, le
  /// message disparaît pour tout le monde) ; false = pour moi UNIQUEMENT
  /// (caché pour cet utilisateur, persisté côté serveur — suivi sur tous
  /// les appareils, les autres membres continuent de voir le message).
  Future<void> supprimer(String messageId, {bool pourToutLeMonde = false}) async {
    await _api.deleteJson(
      '/api/yeshua-connect/messages/$messageId/delete',
      queryParameters: {'forEveryone': pourToutLeMonde ? 'true' : 'false'},
    );
  }

  /// ⭐ V2.29.17 — SUPPRESSION MULTIPLE façon Telegram/WhatsApp : supprime
  /// plusieurs messages en UNE action (texte, audio, image, vidéo,
  /// document… tous les types) via POST /messages/delete-bulk.
  /// [pourToutLeMonde] : true = « pour tous » — seuls MES messages (ou
  /// modération) sont acceptés, le serveur ignore les autres et les
  /// renvoie dans `deniedIds` ; false = « pour moi » — n'importe quel
  /// message, caché uniquement pour cet utilisateur sur tous ses appareils.
  /// Retourne les ids réellement supprimés.
  Future<List<String>> supprimerPlusieurs(
    List<String> ids, {
    bool pourToutLeMonde = false,
  }) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/messages/delete-bulk',
      body: {'ids': ids, 'forEveryone': pourToutLeMonde},
    );
    if (data is Map) {
      final supprimes = data['deletedIds'];
      if (supprimes is List) {
        return supprimes.whereType<String>().toList();
      }
    }
    return ids;
  }

  /// Transfère un message vers une autre conversation.
  Future<void> transferer(String messageId, String conversationCibleId) async {
    await _api.postJson(
      '/api/yeshua-connect/messages/$messageId/forward',
      body: {'targetChannelId': conversationCibleId},
    );
  }

  /// Vote à un sondage — ⭐ V1.6 : CORRECTION DU FORMAT.
  /// L'API web `POST /api/yeshua-connect/polls/[id]/vote` attend
  /// `{ optionId }` (SINGULIER, une option par appel) — V1.5 envoyait
  /// `{ optionIds: [...] }` → 400 « optionId requis » à CHAQUE vote.
  /// Pour un sondage multi, le web appelle la route une fois par option
  /// cochée ; un sondage mono remplace automatiquement l'ancien vote
  /// côté serveur (deleteMany avant create).
  Future<void> voter(String pollId, String optionId) async {
    await _api.postJson(
      '/api/yeshua-connect/polls/$pollId/vote',
      body: {'optionId': optionId},
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // ⭐ V1.5 — CRÉATION DE SONDAGES (route /polls, parité web)
  // ═══════════════════════════════════════════════════════════════════

  /// Crée un sondage dans un canal : message type POLL + question + ≥ 2
  /// options (+ choix multiples éventuel). L'appartenance au canal est
  /// vérifiée côté serveur (rôles pastoraux : tous les canaux).
  Future<void> creerSondage(
    String conversationId,
    String question,
    List<String> options, {
    bool isMulti = false,
  }) async {
    await _api.postJson(
      '/api/yeshua-connect/polls',
      body: {
        'channelId': conversationId,
        'question': question,
        'options': options,
        'isMulti': isMulti,
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // ⭐ V4.21 — MESSAGES PROGRAMMÉS SUPPRIMÉS : programmer() et
  // mesProgrammes() retirés — la route web /api/yeshua-connect/
  // scheduled-messages n'existe plus (chaque consultation de messagerie
  // scannait la table ScheduledMessage et réveillait la base Neon en
  // continu — facture 158 $/3 mois).
  // ═══════════════════════════════════════════════════════════════════

  // ═══════════════════════════════════════════════════════════════════
  // ⭐ V3.21 — PIÈCES JOINTES + NOTES VOCALES (upload multipart)
  // ═══════════════════════════════════════════════════════════════════

  /// Envoie une pièce jointe (image/vidéo/fichier) — multipart {file, type},
  /// même route que le web (R2 en production, data-URL en dev).
  /// [cheminFichier] : chemin local du fichier à uploader.
  /// [type] : 'IMAGE' | 'VIDEO' | 'FILE' | 'AUDIO' (défaut FILE).
  Future<MessageModel> envoyerPieceJointe(
    String conversationId,
    String cheminFichier,
    String nomFichier, {
    String type = 'FILE',
    String mimeType = 'application/octet-stream',
  }) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        cheminFichier,
        filename: nomFichier,
        contentType: DioMediaType.parse(mimeType),
      ),
      'type': type,
    });
    final data = await _api.postFormJson(
      '/api/yeshua-connect/conversations/$conversationId/messages/attachment',
      formData,
    );
    if (data is Map) {
      return MessageModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException("Échec de l'envoi de la pièce jointe.");
  }

  /// Envoie une note vocale (enregistrement .m4a/.aac) — type AUDIO +
  /// durée en secondes.
  Future<MessageModel> envoyerNoteVocale(
    String conversationId,
    String cheminFichier, {
    required int dureeSecondes,
  }) async {
    return envoyerPieceJointe(
      conversationId,
      cheminFichier,
      'note_vocale.m4a',
      type: 'AUDIO',
      mimeType: 'audio/mp4',
    ).then((message) {
      // La durée est portée par le message serveur (colonne duration) —
      // le renvoi du message est déjà complet.
      return message;
    });
  }
}
