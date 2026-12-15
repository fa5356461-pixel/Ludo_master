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
    expect(find.text('PLAY WITH FRIENDS'), findsOneWidget);
    expect(find.text('PRACTICE'), findsOneWidget);

    await tester.tap(find.text('PLAY WITH FRIENDS'));
    await tester.pumpAndSettle();

    expect(find.text('RED: Roll the dice'), findsOneWidget);
    expect(find.text('RED'), findsWidgets);
    expect(find.text('ROLL YOUR DICE  •  TAP A GLOWING TOKEN TO MOVE'), findsOneWidget);
  });

  testWidgets('practice mode identifies CPU opponents and opens board', (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    await tester.pumpWidget(const LudoMaster());
    await tester.tap(find.text('PRACTICE'));
    await tester.pumpAndSettle();

    expect(find.text('RED: Roll the dice'), findsOneWidget);
    expect(find.text('BLUE CPU'), findsOneWidget);
    expect(find.text('YELLOW CPU'), findsOneWidget);
    expect(find.text('GREEN CPU'), findsOneWidget);
  });
}