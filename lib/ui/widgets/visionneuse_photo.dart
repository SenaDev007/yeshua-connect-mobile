/// ⭐ V2.20.0 — VISIONNEUSE PHOTO PLEIN ÉCRAN ZOOMABLE.
///
/// Retour utilisateur : « les images s'affichent en portrait ; si l'image
/// originale est en paysage, l'application la découpe. Il faut que ce soit
/// automatique : portrait vu en portrait, paysage vu en paysage, EXACTEMENT
/// dans son originalité, avec possibilité de ZOOMER. »
///
/// Cette visionneuse est utilisée par la Galerie, le carrousel Communauté
/// et les slides photo de l'accueil (appui → plein écran) :
///   · `BoxFit.contain` → l'image est montrée ENTIÈRE, dans SON orientation
///     d'origine (jamais de recadrage) ;
///   · pincement + glissement (InteractiveViewer) pour zoomer/panorer ;
///   · double appui → bascule zoom ×2.5 ↔ écran entier ;
///   · légende (titre / légende) affichée sous l'image, fond nuit.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Ouvre la visionneuse plein écran sur [url] (légendes optionnelles).
/// À appeler avec l'URL déjà résolue (`resoudreUrl()`).
Future<void> ouvrirVisionneusePhoto(
  BuildContext context, {
  required String url,
  String titre = '',
  String legende = '',
}) {
  if (url.isEmpty) return Future.value();
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) => VisionneusePhoto(
        url: url,
        titre: titre,
        legende: legende,
      ),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
      transitionDuration: const Duration(milliseconds: 220),
    ),
  );
}

class VisionneusePhoto extends StatefulWidget {
  final String url;
  final String titre;
  final String legende;

  const VisionneusePhoto({
    super.key,
    required this.url,
    this.titre = '',
    this.legende = '',
  });

  @override
  State<VisionneusePhoto> createState() => _VisionneusePhotoState();
}

class _VisionneusePhotoState extends State<VisionneusePhoto>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformation = TransformationController();
  AnimationController? _animation;
  TapDownDetails? _detailsDoubleTap;

  static const double _zoomDouble = 2.5;

  void _surDoubleTap(TapDownDetails details) {
    _detailsDoubleTap = details;
  }

  // `onDoubleTap` attend `void Function()` — la position du zoom vient de
  // `_detailsDoubleTap`, capturée au `onDoubleTapDown` (ligne 70).
  void _apresDoubleTap() {
    final d = _detailsDoubleTap;
    _detailsDoubleTap = null;
    if (d == null) return;

    final position = d.localPosition;
    final actuel = _transformation.value;
    final dejaZoome = actuel.getMaxScaleOnAxis() > 1.05;

    final cible = dejaZoome
        ? Matrix4.identity()
        : (Matrix4.identity()
          ..translate(position.dx, position.dy)
          ..scale(_zoomDouble)
          ..translate(-position.dx, -position.dy));

    _animer(actuel, cible);
  }

  void _animer(Matrix4 from, Matrix4 to) {
    _animation?.dispose();
    final ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 0,
    );
    _animation = ctl;
    final anim = Matrix4Tween(begin: from, end: to).animate(
      CurvedAnimation(parent: ctl, curve: Curves.easeOutCubic),
    );
    void ecouter() {
      _transformation.value = anim.value;
    }

    ctl.addListener(ecouter);
    ctl.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        ctl.removeListener(ecouter);
        ctl.dispose();
        if (mounted && _animation == ctl) _animation = null;
      }
    });
    ctl.forward();
  }

  @override
  void dispose() {
    _animation?.dispose();
    _transformation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── L'image ENTIÈRE (jamais recadrée), zoomable ──
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: _transformation,
              panEnabled: true,
              scaleEnabled: true,
              minScale: 1.0,
              maxScale: 6.0,
              boundaryMargin: const EdgeInsets.all(double.infinity),
              child: Center(
                child: Image.network(
                  widget.url,
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  errorBuilder: (_, __, ___) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.broken_image_outlined,
                          size: 52, color: Color(0x85FFFFFF)),
                      SizedBox(height: 12),
                      Text(
                        'Image indisponible',
                        style: TextStyle(color: Color(0x85FFFFFF), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── Détection du double appui (transparent — ne bloque ni le
          //    pincement de l'InteractiveViewer ni son glissement) ──
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onDoubleTapDown: _surDoubleTap,
              onDoubleTap: _apresDoubleTap,
            ),
          ),

          // ── Barre du haut : retour ──
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.12),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).pop(),
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.close_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Légende (titre de la photo) en bas ──
          if (widget.titre.isNotEmpty || widget.legende.isNotEmpty)
            Align(
              alignment: Alignment.bottomLeft,
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  16,
                  24,
                  16,
                  MediaQuery.of(context).padding.bottom + 16,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xB3000000)],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.titre.isNotEmpty)
                      Text(
                        widget.titre,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                        ),
                      ),
                    if (widget.legende.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.legende,
                        style: const TextStyle(
                          color: AppColors.orPastel,
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    const Text(
                      'Pincez pour zoomer · double appui ×2.5 · glissez pour déplacer',
                      style: TextStyle(color: Color(0x99FFFFFF), fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
