import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home.dart';
import 'screens/tontines_screen.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = TontineStore();
  await store.load();
  runApp(TontineApp(store: store));
}

/// Largeur maximale de l'application : sur un ordinateur, elle s'affiche
/// dans une colonne centrée au lieu de s'étirer sur tout l'écran.
const double maxAppWidth = 520;

class TontineApp extends StatelessWidget {
  const TontineApp({super.key, required this.store});
  final TontineStore store;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      notifier: store,
      child: MaterialApp(
        title: 'Ma Tontine',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => _CenteredFrame(child: child!),
        home: const _Root(),
      ),
    );
  }
}

class _CenteredFrame extends StatelessWidget {
  const _CenteredFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width <= maxAppWidth + 40) return child; // téléphone : plein écran
    return ColoredBox(
      color: const Color(0xFFE3EAE6),
      child: Center(
        child: Container(
          width: maxAppWidth,
          decoration: const BoxDecoration(
            boxShadow: [
              BoxShadow(
                  color: Color(0x22000000), blurRadius: 24, spreadRadius: 2),
            ],
          ),
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(size: Size(maxAppWidth, MediaQuery.sizeOf(context).height)),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return store.hasCurrent ? const HomeShell() : const TontinesScreen();
  }
}
