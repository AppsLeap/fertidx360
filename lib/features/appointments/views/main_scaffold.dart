import 'package:flutter/material.dart';
import '../../dashboard/views/dashboard_view.dart';
import '../../calendar/views/calendar_view.dart';
import '../../analytics/views/analytics_view.dart';
import 'appointments_experts_list.dart';
import 'package:ferti_360/features/profile/views/profile_view.dart';
import 'package:ferti_360/features/notifications/views/notifications_view.dart';
import 'package:ferti_360/core/services/notification_service.dart';

class MainScaffold extends StatefulWidget {
  final int age;
  final DateTime firstDayOfPeriod;
  final int cycleLength;
  final List<String> selectedSymptoms;
  final Map<String, List<String>> categorizedSymptoms;
  final String otherIssues;

  const MainScaffold({
    super.key,
    required this.age,
    required this.firstDayOfPeriod,
    required this.cycleLength,
    this.selectedSymptoms = const [],
    this.categorizedSymptoms = const {},
    this.otherIssues = '',
  });

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _selectedIndex = 0;

  // ============================================================
  // LOGGING
  // ============================================================

  void _log(String message) {
    debugPrint('[MainScaffold] $message');
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  void _onItemTapped(int index) {
    _log('Bottom navigation selected: $index');

    setState(() {
      _selectedIndex = index;
    });
  }

  // ============================================================
  // NOTIFICATIONS
  // ============================================================

  void _openNotifications() {
    _log('Opening NotificationsView.');

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const NotificationsView(),
      ),
    );
  }

  // ============================================================
  // PROFILE
  // ============================================================

  void _openProfile() {
    _log('Opening ProfileView.');

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ProfileView(),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    _log('Building MainScaffold.');

    final int unreadCount =
        NotificationProvider.of(context).unreadCount;

    return Scaffold(
      backgroundColor: Colors.white,

      // ========================================================
      // APP BAR
      // ========================================================

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,

        title: Row(
          children: [
            Image.asset(
              'assets/logo.png',
              width: 28,
              height: 28,
            ),

            const SizedBox(width: 8),

            const Text(
              'FertiDx 360',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5DADA4),
              ),
            ),
          ],
        ),

        // ======================================================
        // APP BAR ACTIONS
        // ======================================================

        actions: [
          // Notifications
          IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  color: Color(0xFF2D2D2D),
                ),

                if (unreadCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE878B4),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          unreadCount > 99
                              ? '99+'
                              : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: _openNotifications,
          ),

          // Profile
          IconButton(
            icon: const Icon(
              Icons.account_circle_outlined,
              color: Color(0xFF2D2D2D),
            ),
            onPressed: _openProfile,
          ),
        ],
      ),

      // ========================================================
      // BODY
      // ========================================================

      body: IndexedStack(
        index: _selectedIndex,
        children: [
          // ----------------------------------------------------
          // DASHBOARD
          // ----------------------------------------------------

          const DashboardContent(),

          // ----------------------------------------------------
          // CALENDAR
          // ----------------------------------------------------

          CalendarContent(
            firstDayOfPeriod: widget.firstDayOfPeriod,
            cycleLength: widget.cycleLength,
          ),

          // ----------------------------------------------------
          // ANALYTICS
          // ----------------------------------------------------

          const AnalyticsContent(),

          // ----------------------------------------------------
          // APPOINTMENTS / EXPERTS
          // ----------------------------------------------------

          const AppointmentsContent(),
        ],
      ),

      // ========================================================
      // BOTTOM NAVIGATION
      // ========================================================

      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          selectedItemColor: const Color(0xFF5DADA4),
          unselectedItemColor: const Color(0xFFB0B0B0),
          selectedFontSize: 12,
          unselectedFontSize: 12,

          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home),
              label: 'Home',
            ),

            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today),
              label: 'Calendar',
            ),

            BottomNavigationBarItem(
              icon: Icon(Icons.show_chart),
              label: 'Charts',
            ),

            BottomNavigationBarItem(
              icon: Icon(Icons.school),
              label: 'Experts',
            ),
          ],
        ),
      ),
    );
  }
}