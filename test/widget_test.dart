import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_master/main.dart';

void main() {
  testWidgets('home opens a playable Ludo board', (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    await tester.pumpWidget(const LudoMaster());
    expect(find.text('LUDO'), findsOneWidget);
    expect(find.text('MASTER'), findsOneWidget);
    expect(find.text('PLAY GAME'), findsOneWidget);

    await tester.tap(find.text('PLAY GAME'));
    await tester.pumpAndSettle();

    expect(find.text('RED PLAYER TURN'), findsOneWidget);
    expect(find.text('Tap your dice to roll, then tap a legal token.'),
        findsOneWidget);
  });
}
