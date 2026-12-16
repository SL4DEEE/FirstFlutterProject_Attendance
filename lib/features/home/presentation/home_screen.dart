import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/auth_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(authRepositoryProvider);
    final user = repository.currentUser;
    if (user == null) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Attendance'),
        actions: [
          IconButton(tooltip: 'Sign out', onPressed: repository.signOut,
              icon: const Icon(Icons.logout_rounded)),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: repository.loadProfile(user.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Could not load your profile: ${snapshot.error}'));
          }
          final profile = snapshot.data;
          if (profile == null || profile['is_active'] != true) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Your account profile is missing or inactive. Contact your university administrator.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final name = profile['full_name'] as String? ?? 'User';
          final role = profile['role'] as String? ?? 'unknown';
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hello, $name', style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 8),
                        Text('Signed in as ${role.toUpperCase()}'),
                        const SizedBox(height: 20),
                        const Text(
                          'Phase 1 and 2 foundation is connected. Role-specific dashboards, academic management, and attendance workflows are next.',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
