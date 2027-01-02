import 'package:flutter/material.dart';
import 'package:ferti_360/features/onboarding/views/role_selection_view.dart';
import 'profile_viewmodel.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  static const Color _teal = Color(0xFF5DADA4);
  static const Color _background = Color(0xFFF5F5F0);

  late final ProfileViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = ProfileViewModel()..loadProfile();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _handleLogout() async {
    final error = await _viewModel.logout();
    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
      return;
    }

    // Session and local storage are cleared: drop every previous route.
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const RoleSelectionView()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (_viewModel.isLoading) {
          return Scaffold(
            backgroundColor: _background,
            appBar: _simpleAppBar(),
            body: const Center(
              child: CircularProgressIndicator(color: _teal),
            ),
          );
        }

        final profile = _viewModel.profile;
        if (_viewModel.hasError || profile == null) {
          return Scaffold(
            backgroundColor: _background,
            appBar: _simpleAppBar(),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _viewModel.errorMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            ),
          );
        }

        return _buildProfile(profile);
      },
    );
  }

  AppBar _simpleAppBar() => AppBar(
    backgroundColor: Colors.white,
    elevation: 0,
    title: const Text('Profile'),
  );

  Widget _buildProfile(ProfileData profile) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF2D2D2D)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Image.asset('assets/logo.png', width: 28, height: 28),
            const SizedBox(width: 8),
            const Text(
              'FertiDx 360',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: _teal,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: _teal.withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(color: _teal, width: 2),
              ),
              child: const Icon(
                Icons.person_outline_rounded,
                size: 50,
                color: _teal,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              profile.email,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D2D2D),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFE878B4),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                profile.role,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 24),

            _card(
              title: 'Account Information',
              children: [
                _buildInfoRow(
                  Icons.email_outlined,
                  'Email / Username',
                  profile.email,
                ),
              ],
            ),
            const SizedBox(height: 20),

            _card(
              title: 'Health & Cycle Profile',
              children: [
                _buildInfoRow(Icons.cake_outlined, 'Age', '${profile.age} Years'),
                _divider(),
                _buildInfoRow(
                  Icons.calendar_today_outlined,
                  'Last Period Start',
                  profile.lastPeriodStart,
                ),
                _divider(),
                _buildInfoRow(
                  Icons.refresh_rounded,
                  'Avg. Cycle Length',
                  '${profile.cycleLength} Days',
                ),
                _divider(),
                _buildInfoRow(
                  Icons.access_time_rounded,
                  'Avg. Period Duration',
                  '${profile.periodDuration} Days',
                ),
              ],
            ),
            const SizedBox(height: 20),

            _card(
              title: 'Selected Symptoms & Notes',
              children: [
                if (!profile.hasSymptoms)
                  const Text(
                    'No symptoms selected',
                    style: TextStyle(color: Color(0xFF7A7A7A), fontSize: 14),
                  )
                else if (profile.hasGroupedSymptoms)
                  for (final group in profile.symptomGroups) ...[
                    _buildCategoryGroup(group),
                    const SizedBox(height: 12),
                  ]
                else
                  _chipWrap(profile.selectedSymptoms, 0.15),
                if (profile.otherIssues.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Other Issues / Notes:',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF5A5A5A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    profile.otherIssues,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF2D2D2D),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _viewModel.isLoggingOut ? null : _handleLogout,
                icon: _viewModel.isLoggingOut
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.red,
                  ),
                )
                    : const Icon(Icons.logout_rounded, color: Colors.red),
                label: const Text(
                  'Log Out',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.red,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: Colors.red, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF2D2D2D),
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _divider() => const Divider(height: 24, color: Color(0xFFE0E0E0));

  Widget _chipWrap(List<String> symptoms, double alpha) {
    return Wrap(
      spacing: 6.0,
      runSpacing: 6.0,
      children: symptoms
          .map(
            (symptom) => Chip(
          label: Text(symptom),
          backgroundColor: _teal.withValues(alpha: alpha),
          labelStyle: const TextStyle(
            color: Color(0xFF2D2D2D),
            fontSize: 13,
          ),
        ),
      )
          .toList(),
    );
  }

  Widget _buildCategoryGroup(SymptomGroup group) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          group.title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _teal,
          ),
        ),
        const SizedBox(height: 6),
        _chipWrap(group.symptoms, 0.12),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: _teal, size: 22),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF7A7A7A),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF2D2D2D),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
