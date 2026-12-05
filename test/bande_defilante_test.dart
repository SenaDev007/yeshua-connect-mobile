// ⭐ Reproduction ciblée : la BANDE DÉFILANTE (live à venir) dans les
// contraintes EXACTES de l'accueil (SliverToBoxAdapter → Container → Row →
// Expanded → ClipRect → LayoutBuilder → AnimatedBuilder → OverflowBox →
// Transform.translate → Text). Si ce montage lève une exception, c'est
// l'OverflowBox V2.27 le coupable du « blanc sous le hero » en release.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class BandeTest extends StatefulWidget {
  const BandeTest({super.key});
  @override
  State<BandeTest> createState() => _BandeTestState();
}

class _BandeTestState extends State<BandeTest>
    with SingleTickerProviderStateMixin {
  AnimationController? _controleur;
  double _largeurTexte = 0;
  static const String texte =
      "Temps de prière et d'exhortation — Afrika • vendredi 5 décembre à "
      "22:30 (aujourd'hui)";

  double _mesurer() {
    final painter = TextPainter(
      text: const TextSpan(
          text: texte,
          style: TextStyle(
              color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: double.infinity);
    return painter.width;
  }

  @override
  void dispose() {
    _controleur?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controleur == null) {
      _largeurTexte = _mesurer();
    }
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, contraintes) {
          final vmax = contraintes.maxWidth;
          final piste = vmax + _largeurTexte;
          final duree = Duration(
              milliseconds: (piste / 55 * 1000).round().clamp(8000, 60000));
          if (_controleur == null) {
            _controleur =
                AnimationController(vsync: this, duration: duree)..repeat();
          } else if (_controleur!.duration != duree) {
            _controleur!.duration = duree;
          }
          return AnimatedBuilder(
            animation: _controleur!,
            builder: (context, _) {
              final x = vmax - _controleur!.value * piste;
              // ⭐ FIX V2.27.1 — même pattern que _TexteDefilant corrigé :
              // UnconstrainedBox horizontal (jamais d'infini, texte
              // intrinsèque), PAS d'OverflowBox (crash taille infinie).
              return UnconstrainedBox(
                constrainedAxis: Axis.horizontal,
                alignment: Alignment.centerLeft,
                child: Transform.translate(
                  offset: Offset(x, 0),
                  child: const Text(
                    texte,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

void main() {
  testWidgets('Bande défilante dans un scrollview — aucun crash de layout',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A0826),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      FlutterLogo(size: 30),
                      SizedBox(width: 9),
                      Expanded(child: BandeTest()),
                      SizedBox(width: 9),
                      Text('LIVE À VENIR',
                          style: TextStyle(color: Colors.white, fontSize: 9.5)),
                    ],
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const Text('SECTION SOUS LA BANDE'),
                  const SizedBox(height: 20),
                  const Text('CARTE 1'),
                  const SizedBox(height: 20),
                  const Text('CARTE 2'),
                ]),
              ),
            ),
          ],
        ),
      ),
    ));

    String levee = '';
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      final e = tester.takeException();
      if (e != null && levee.isEmpty) levee = '$e';
    }
    debugPrint(levee.isEmpty ? 'AUCUNE EXCEPTION' : 'EXCEPTION : $levee');
    expect(levee, isEmpty);
    expect(find.text('SECTION SOUS LA BANDE'), findsOneWidget);
  });
}
