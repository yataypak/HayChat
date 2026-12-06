import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haychat/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('home navigation opens the settings page', (tester) async {
    await tester.pumpWidget(const HayChatApp());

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
    await tester.pumpWidget(const HayChatApp());

    await tester.enterText(find.byType(TextField).first, 'Ayşe');
    await tester.pumpAndSettle();

    expect(find.text('Fotoğrafları gönderdim 🙂'), findsOneWidget);
    expect(find.text('Tamamdır, görüşürüz.'), findsNothing);
  });
}
