import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hay_varotra/main.dart';

void main() {
  testWidgets('Hay varotra app launches', (WidgetTester tester) async {
    await tester.pumpWidget(const RentabiliteLibreApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
