import 'package:flutter_test/flutter_test.dart';
import 'package:her_net/app.dart';

void main() {
  testWidgets('shows setup instructions while backend is not configured', (
    tester,
  ) async {
    await tester.pumpWidget(const HerNetApp(isConfigured: false));
    expect(find.text('HER-NET'), findsOneWidget);
    expect(find.textContaining('dedicated Supabase project'), findsOneWidget);
  });
}
