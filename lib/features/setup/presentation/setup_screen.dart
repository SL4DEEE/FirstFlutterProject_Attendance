import 'package:material_ui/material_ui.dart';

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.school_rounded,
                        size: 42, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 20),
                    Text('Connect your Supabase project',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 12),
                    const Text(
                      'Start the app with SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY dart-defines. '
                      'Apply the migration in supabase/migrations before signing in.',
                    ),
                    const SizedBox(height: 20),
                    const SelectableText(
                      'flutter run --dart-define=SUPABASE_URL=https://... '
                      '--dart-define=SUPABASE_PUBLISHABLE_KEY=...',
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Use only the project publishable (or legacy anon) key in this client. '
                      'Never include a service-role key.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
