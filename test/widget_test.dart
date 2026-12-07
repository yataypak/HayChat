import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haychat/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('home opens the settings tab', (tester) async {
    await tester.pumpWidget(const HayChatApp());
    await tester.pump();

    expect(find.text('HayChat'), findsOneWidget);
    await tester.tap(find.text('Ayarlar'));
    await tester.pump();

    expect(find.text('Hesap ve profil'), findsOneWidget);
    expect(find.text('GÖRÜNÜM'), findsOneWidget);
    expect(find.text('GİZLİLİK VE GÜVENLİK'), findsOneWidget);
  });
}
