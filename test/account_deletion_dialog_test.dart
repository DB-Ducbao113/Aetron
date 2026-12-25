import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/helpers/account_deletion_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'dismisses deleting account dialog cleanly when auth sign-out unmounts caller',
    (tester) async {
      final signedIn = ValueNotifier<bool>(true);
      var loginTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: signedIn,
            builder: (context, isSignedIn, _) {
              if (!isSignedIn) {
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => loginTapped = true,
                      child: const Text('Login screen ready'),
                    ),
                  ),
                );
              }
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => unawaited(
                      executeAccountDeletionWithDialog(
                        context: context,
                        lang: AppLanguage.en,
                        onDelete: () async {
                          await Future<void>.delayed(
                            const Duration(milliseconds: 20),
                          );
                          // Simulate AuthWrapper switching to LoginScreen as
                          // signOutIfCurrentUser() fires before onDelete returns.
                          signedIn.value = false;
                          await Future<void>.delayed(
                            const Duration(milliseconds: 20),
                          );
                        },
                      ),
                    ),
                    child: const Text('Confirm Delete'),
                  ),
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Confirm Delete'));
      await tester.pump();
      expect(find.text('Deleting account...'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();

      expect(find.text('Deleting account...'), findsNothing);
      expect(find.text('Login screen ready'), findsOneWidget);
      expect(
        find.text('Account and all data deleted successfully.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Login screen ready'));
      expect(loginTapped, isTrue);
    },
  );

  testWidgets(
    'pops pushed child route (SettingsScreen) and progress dialog on sign-out',
    (tester) async {
      final signedIn = ValueNotifier<bool>(true);

      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: signedIn,
            builder: (context, isSignedIn, _) {
              if (!isSignedIn) {
                return const Scaffold(body: Text('Login root'));
              }
              return Scaffold(
                body: ElevatedButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (settingsCtx) => Scaffold(
                        body: ElevatedButton(
                          onPressed: () => unawaited(
                            executeAccountDeletionWithDialog(
                              context: settingsCtx,
                              lang: AppLanguage.vi,
                              onDelete: () async {
                                await Future<void>.delayed(
                                  const Duration(milliseconds: 10),
                                );
                                signedIn.value = false;
                              },
                            ),
                          ),
                          child: const Text('Trigger Delete'),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Open Settings'),
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Trigger Delete'));
      await tester.pump();
      expect(find.text('Đang xóa tài khoản...'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpAndSettle();

      expect(find.text('Đang xóa tài khoản...'), findsNothing);
      expect(find.text('Trigger Delete'), findsNothing);
      expect(find.text('Login root'), findsOneWidget);
    },
  );

  testWidgets('dismisses progress dialog and shows error when deletion throws', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => unawaited(
                executeAccountDeletionWithDialog(
                  context: context,
                  lang: AppLanguage.en,
                  onDelete: () async {
                    await Future<void>.delayed(
                      const Duration(milliseconds: 10),
                    );
                    throw StateError('network_down');
                  },
                ),
              ),
              child: const Text('Delete Fails'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Delete Fails'));
    await tester.pump();
    expect(find.text('Deleting account...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpAndSettle();

    expect(find.text('Deleting account...'), findsNothing);
    expect(find.textContaining('Error deleting account:'), findsOneWidget);
  });
}
