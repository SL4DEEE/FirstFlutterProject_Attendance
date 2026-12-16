import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_attendance/features/setup/presentation/setup_screen.dart';

void main() {
  testWidgets('setup screen explains Supabase configuration', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SetupScreen()));

    expect(find.text('Connect your Supabase project'), findsOneWidget);
    expect(find.textContaining('SUPABASE_URL'), findsWidgets);
    expect(find.textContaining('Never include a service-role key.'), findsOneWidget);
  });
}
