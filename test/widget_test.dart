import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haychat/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpHome(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HayChatHome(
          themeMode: ThemeMode.system,
          onThemeChanged: (_) {},
          onLogout: () {},
        ),
      ),
    );
  }

  testWidgets('app requires authentication before showing conversations', (tester) async {
    await tester.pumpWidget(const HayChatApp());
    await tester.pump();

    expect(find.text('HayChat’e hoş geldin'), findsOneWidget);
    expect(find.text('Giriş yap'), findsOneWidget);
    expect(find.text('Sohbetler'), findsNothing);
  });

  testWidgets('home navigation opens the settings page', (tester) async {
    await pumpHome(tester);

    expect(find.text('HayChat'), findsOneWidget);
    await tester.tap(find.text('Ayarlar'));
    await tester.pumpAndSettle();

    final settingsScroll = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );

    await tester.scrollUntilVisible(
      find.text('GİZLİLİK VE GÜVENLİK'),
      250,
      scrollable: settingsScroll,
    );
    expect(find.text('GİZLİLİK VE GÜVENLİK'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('DEPOLAMA VE VERİ'),
      300,
      scrollable: settingsScroll,
    );
    expect(find.text('DEPOLAMA VE VERİ'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Güncellemeler'),
      300,
      scrollable: settingsScroll,
    );
    expect(find.text('Güncellemeler'), findsOneWidget);
  });

  testWidgets('chat search filters the sample conversation list', (tester) async {
    await pumpHome(tester);

    await tester.enterText(find.byType(TextField).first, 'Ayşe');
    await tester.pumpAndSettle();

    expect(find.text('Fotoğrafları gönderdim 🙂'), findsOneWidget);
    expect(find.text('Tamamdır, görüşürüz.'), findsNothing);
  });

  testWidgets('opens a preview thread and adds a local message', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.widgetWithText(ListTile, 'Ayşe'));
    await tester.pumpAndSettle();

    expect(find.text('Önizleme sohbeti'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('chat-message-composer')),
      'Merhaba HayChat',
    );
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    expect(find.text('Merhaba HayChat'), findsOneWidget);
    expect(
      find.textContaining('Demo modu: mesajlar yalnızca bu uygulama oturumunda görünür'),
      findsOneWidget,
    );
  });
}
