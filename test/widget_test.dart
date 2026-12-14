import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_master/main.dart';

void main() {
  testWidgets('home opens a playable Ludo board', (tester) async {
    await tester.view.setPhysicalSize(const Size(900, 900));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const LudoMaster());
    expect(find.text('LUDO MASTER'), findsOneWidget);
    expect(find.text('PLAY GAME'), findsOneWidget);

    await tester.tap(find.text('PLAY GAME'));
    await tester.pumpAndSettle();

    expect(find.text('RED PLAYER TURN'), findsOneWidget);
    expect(find.text('Tap your dice to roll, then tap a legal token.'), findsOneWidget);
  });
}
