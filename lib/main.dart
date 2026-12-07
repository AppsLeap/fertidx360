
import 'package:flutter/material.dart';

import 'package:ferti_360/features/appointments/views/main_scaffold.dart';
import 'package:ferti_360/features/onboarding/views/role_selection_view.dart';
import 'package:ferti_360/features/onboarding/views/onboarding_view.dart';
import 'package:ferti_360/core/services/notification_service.dart';
import 'package:ferti_360/storage/storage.dart';
import 'package:ferti_360/storage/cognito_auth_service.dart';
import 'package:ferti_360/storage/authentication.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notificationService = NotificationService();

  final bool isLoggedIn =
  await CognitoAuthService.isLoggedIn();

  runApp(
    MyApp(
      isLoggedIn: isLoggedIn,
      notificationService: notificationService,
    ),
  );
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  final NotificationService notificationService;

  const MyApp({
    super.key,
    required this.isLoggedIn,
    required this.notificationService,
  });

  @override
  Widget build(BuildContext context) {
    return NotificationProvider(
      service: notificationService,
      child: MaterialApp(
        title: 'FertiDx 360',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF5DADA4),
          ),
          useMaterial3: true,
        ),
        home: isLoggedIn
            ? const MainScaffoldLoader()
            : const RoleSelectionView(),
      ),
    );
  }
}

class MainScaffoldLoader extends StatelessWidget {
  const MainScaffoldLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: Storage.getProfileData(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                color: Color(0xFF5DADA4),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text('Unable to load your profile.'),
            ),
          );
        }

        final data = snapshot.data;

        if (data == null ||
            !Authentication.isProfileComplete(data)) {
          return const OnboardingView();
        }

        return MainScaffold(
          age: (data['age'] as num?)?.toInt() ?? 25,
          firstDayOfPeriod: DateTime.tryParse(
            data['first_day_of_period']?.toString() ?? '',
          ) ??
              DateTime.now(),
          cycleLength:
          (data['cycle_length'] as num?)?.toInt() ?? 28,
          selectedSymptoms:
          (data['selected_symptoms'] as List<dynamic>?)
              ?.map((item) => item.toString())
              .toList() ??
              [],
          otherIssues:
          data['other_issues']?.toString() ?? '',
        );
      },
    );
  }
}
