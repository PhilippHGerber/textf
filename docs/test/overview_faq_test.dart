// ignore_for_file: no-magic-number

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textf_docs/sections/docs/overview_page.dart';
import 'package:textf_docs/seo/faq_entry.dart';

void main() {
  testWidgets('Overview page shows every FAQ question and answer', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: OverviewPage())));

    expect(find.text('Frequently asked questions'), findsOneWidget);
    expect(faqEntries.length, inInclusiveRange(5, 6));
    for (final entry in faqEntries) {
      expect(find.text(entry.question), findsOneWidget);
      expect(find.text(entry.answer), findsOneWidget);
    }
  });
}
