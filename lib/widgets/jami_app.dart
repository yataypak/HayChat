import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/themes.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/widgets/app_lock.dart';
import 'package:fluffychat/widgets/haychat_startup_splash.dart';
import 'package:fluffychat/widgets/theme_builder.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../pages/jami/jami_home_page.dart';

class HayChatJamiApp extends StatelessWidget {
  final SharedPreferences store;
  final String? pincode;
  final bool useBiometrics;

  const HayChatJamiApp({
    super.key,
    required this.store,
    required this.pincode,
    required this.useBiometrics,
  });

  @override
  Widget build(BuildContext context) => ThemeBuilder(
    builder: (context, themeMode, primaryColor) => MaterialApp(
      title: AppSettings.applicationName.value,
      themeMode: themeMode,
      debugShowCheckedModeBanner: false,
      theme: FluffyThemes.buildTheme(context, Brightness.light, primaryColor),
      darkTheme: FluffyThemes.buildTheme(context, Brightness.dark, primaryColor),
      localizationsDelegates: [
        ...L10n.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
        ...GlobalWidgetsLocalizations.delegates,
        ...GlobalCupertinoLocalizations.delegates,
      ],
      supportedLocales: L10n.supportedLocales,
      home: AppLockWidget(
        pincode: pincode,
        useBiometrics: useBiometrics,
        isLoggedIn: true,
        child: HayChatStartupSplash(child: JamiHomePage(store: store)),
      ),
    ),
  );
}
