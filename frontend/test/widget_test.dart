import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:tea_stock_manager/features/authentication/presentation/auth_entry_screen.dart';

void main() {
  testWidgets('renders the Part 1 navigation foundation', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthEntryScreen()));
    await tester.pump();

    expect(find.text('အကောင့်ဝင်ရန်'), findsNWidgets(2));
    expect(find.text('Boss မှတ်ပုံတင်ရန်'), findsOneWidget);

    await tester.tap(find.text('Boss မှတ်ပုံတင်ရန်'));
    await tester.pumpAndSettle();

    expect(find.text('Boss အကောင့် စတင်မှတ်ပုံတင်ရန်'), findsOneWidget);
  });
}
