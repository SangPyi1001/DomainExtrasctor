import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/app/domain_extractor_app.dart';

void main() {
  testWidgets('App renders domain extractor root', (WidgetTester tester) async {
    await tester.pumpWidget(const DomainExtractorApp());

    expect(find.text('Domain Extractor'), findsOneWidget);
  });
}
