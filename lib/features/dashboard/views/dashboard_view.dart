import 'package:flutter/material.dart';
import 'package:ferti_360/storage/storage.dart';

// ============================================================
// CYCLE CALCULATOR
// ============================================================

class CycleCalculator {
  CycleCalculator._();

  static const int _menstrualEnd = 5;
  static const int _follicularEnd = 13;
  static const int _ovulationEnd = 15;

  static DateTime normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static int calculateCycleDay({
    required DateTime firstDayOfPeriod,
    required int cycleLength,
  }) {
    if (cycleLength <= 0) {
      throw ArgumentError('Cycle length must be greater than zero.');
    }

    final DateTime today = normalizeDate(DateTime.now());
    final DateTime startDate = normalizeDate(firstDayOfPeriod);

    final int elapsedDays = today.difference(startDate).inDays;

    if (elapsedDays < 0) {
      return 1;
    }

    return elapsedDays + 1;
  }
  static DateTime calculateNextPeriod({
    required DateTime firstDayOfPeriod,
    required int cycleLength,
  }) {
    if (cycleLength <= 0) {
      throw ArgumentError('Cycle length must be greater than zero.');
    }

    final DateTime startDate = normalizeDate(firstDayOfPeriod);

    return startDate.add(Duration(days: cycleLength));
  }

  static String getPhase(int cycleDay) {
    if (cycleDay <= _menstrualEnd) {
      return 'Menstrual Phase';
    }

    if (cycleDay <= _follicularEnd) {
      return 'Follicular Phase';
    }

    if (cycleDay <= _ovulationEnd) {
      return 'Ovulation Phase';
    }

    return 'Luteal Phase';
  }
}

// ============================================================
// DASHBOARD CONTENT
// ============================================================

class DashboardContent extends StatefulWidget {
  const DashboardContent({super.key});

  @override
  State<DashboardContent> createState() => _DashboardContentState();
}

// ============================================================
// DASHBOARD STATE
// ============================================================

class _DashboardContentState extends State<DashboardContent> {
  final ScrollController _scrollController = ScrollController();

  bool _isLoading = true;
  String? _errorMessage;

  DateTime? _firstDayOfPeriod;
  int? _cycleLength;

  int? _cycleDay;
  DateTime? _nextPeriod;
  String? _currentPhase;

  // ============================================================
  // LOGGING
  // ============================================================

  void _log(String message) {
    debugPrint('[DashboardContent] $message');
  }

  // ============================================================
  // LOAD LOCALLY STORED PROFILE
  // ============================================================

  Future<void> _loadProfileData() async {
    _log('Loading locally stored patient profile.');

    try {
      final Map<String, dynamic>? profileData =
      await Storage.getProfileData();

      if (profileData == null) {
        _log('No profile data found in secure storage.');

        if (mounted) {
          setState(() {
            _errorMessage = 'No saved profile data found.';
            _isLoading = false;
          });
        }

        return;
      }

      _log('Local profile data retrieved.');

      final dynamic periodDateValue =
      profileData['first_day_of_period'];

      final dynamic cycleLengthValue =
      profileData['cycle_length'];

      if (periodDateValue == null || cycleLengthValue == null) {
        _log('Required cycle fields are missing.');

        if (mounted) {
          setState(() {
            _errorMessage =
            'Your period date or cycle length is missing.';
            _isLoading = false;
          });
        }

        return;
      }

      final DateTime? parsedPeriodDate =
      DateTime.tryParse(periodDateValue.toString());

      final int? parsedCycleLength =
      int.tryParse(cycleLengthValue.toString());

      if (parsedPeriodDate == null || parsedCycleLength == null) {
        _log('Stored profile data could not be parsed.');

        if (mounted) {
          setState(() {
            _errorMessage = 'Unable to read your saved cycle data.';
            _isLoading = false;
          });
        }

        return;
      }

      if (parsedCycleLength <= 0) {
        _log('Invalid cycle length detected.');

        if (mounted) {
          setState(() {
            _errorMessage = 'Invalid cycle length found in your profile.';
            _isLoading = false;
          });
        }

        return;
      }

      _log('Profile values parsed successfully.');

      // Calculate cycle information using locally stored data.
      final int calculatedCycleDay =
      CycleCalculator.calculateCycleDay(
        firstDayOfPeriod: parsedPeriodDate,
        cycleLength: parsedCycleLength,
      );

      final DateTime predictedPeriod =
      CycleCalculator.calculateNextPeriod(
        firstDayOfPeriod: parsedPeriodDate,
        cycleLength: parsedCycleLength,
      );

      final String calculatedPhase =
      CycleCalculator.getPhase(calculatedCycleDay);

      _log('Cycle calculations completed.');

      if (!mounted) return;

      setState(() {
        _firstDayOfPeriod = parsedPeriodDate;
        _cycleLength = parsedCycleLength;
        _cycleDay = calculatedCycleDay;
        _nextPeriod = predictedPeriod;
        _currentPhase = calculatedPhase;
        _errorMessage = null;
        _isLoading = false;
      });

      _log('Dashboard data loaded successfully.');
    } catch (e, stackTrace) {
      _log('Profile loading failed: $e');
      _log('Stack trace: $stackTrace');

      if (!mounted) return;

      setState(() {
        _errorMessage = 'Unable to load your dashboard.';
        _isLoading = false;
      });
    }
  }

  // ============================================================
  // DATE FORMATTER
  // ============================================================

  String _formatDate(DateTime date) {
    const List<String> months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${months[date.month - 1]} ${date.day}';
  }

  // ============================================================
  // AI INSIGHTS
  // ============================================================

  void _showPremiumMessage() {
    _log('AI Insights button clicked.');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Premium feature coming soon!'),
        backgroundColor: Color(0xFF5DADA4),
      ),
    );
  }

  // ============================================================
  // LIFECYCLE
  // ============================================================

  @override
  void initState() {
    super.initState();

    _log('Dashboard initialized.');
    _loadProfileData();
  }

  @override
  void dispose() {
    _log('Dashboard disposed.');

    _scrollController.dispose();

    super.dispose();
  }

  // ============================================================
  // LOADING UI
  // ============================================================

  Widget _buildLoadingView() {
    return const Center(
      child: CircularProgressIndicator(
        color: Color(0xFF5DADA4),
      ),
    );
  }

  // ============================================================
  // ERROR UI
  // ============================================================

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: Color(0xFFE878B4),
            ),

            const SizedBox(height: 16),

            Text(
              _errorMessage ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF2D2D2D),
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: () {
                _log('Retry loading profile clicked.');

                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });

                _loadProfileData();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5DADA4),
                foregroundColor: Colors.white,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // CYCLE DAY CARD
  // ============================================================

  Widget _buildCycleDayCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF5DADA4),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Text(
            'CYCLE DAY',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: 1.2,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            '$_cycleDay',
            style: const TextStyle(
              fontSize: 80,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1,
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.25),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _currentPhase!,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PREDICTED NEXT PERIOD CARD
  // ============================================================

  Widget _buildNextPeriodCard() {
    final DateTime today =
    CycleCalculator.normalizeDate(DateTime.now());

    final DateTime expectedDate =
    CycleCalculator.normalizeDate(_nextPeriod!);

    final int daysOverdue =
        today.difference(expectedDate).inDays;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF5F9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFFFE5EF),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.calendar_today,
              color: Color(0xFFE878B4),
              size: 32,
            ),

            const SizedBox(height: 12),

            const Text(
              'Predicted\nNext Period',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF7A7A7A),
                height: 1.3,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              _formatDate(_nextPeriod!),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2D2D2D),
              ),
            ),

            // Show overdue information
            if (daysOverdue > 0) ...[
              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE5E5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 4),

                    Text(
                      '$daysOverdue days Delayed',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFD9534F),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // AVERAGE CYCLE LENGTH CARD
  // ============================================================

  Widget _buildCycleLengthCard() {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FFFE),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFD4F5F3),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.refresh,
              color: Color(0xFF5DADA4),
              size: 32,
            ),

            const SizedBox(height: 12),

            const Text(
              'Avg.\nCycle\nLength',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF7A7A7A),
                height: 1.3,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              '$_cycleLength',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2D2D2D),
              ),
            ),

            const Text(
              'Days',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D2D2D),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // AI INSIGHTS CARD
  // ============================================================

  Widget _buildAIInsightsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAF8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE8E8E3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Flexible(
                child: Text(
                  'AI-Powered Insights',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D2D2D),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF9E6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFFFD700),
                    width: 1,
                  ),
                ),
                child: const Text(
                  'PREMIUM',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD4A017),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          const Text(
            'Get personalized insights based on your logged data '
                'using our advanced AI engine.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF7A7A7A),
              height: 1.5,
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _showPremiumMessage,
              icon: const Icon(
                Icons.auto_awesome,
                size: 18,
              ),
              label: const Text(
                'Unlock AI Insights',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5DADA4),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DASHBOARD UI
  // ============================================================

  Widget _buildDashboard() {
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: false,
      thickness: 4,
      radius: const Radius.circular(2),
      child: SingleChildScrollView(
        controller: _scrollController,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your Daily Snapshot',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2D2D2D),
                ),
              ),

              const SizedBox(height: 20),

              _buildCycleDayCard(),

              const SizedBox(height: 20),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildNextPeriodCard(),

                  const SizedBox(width: 16),

                  _buildCycleLengthCard(),
                ],
              ),

              const SizedBox(height: 24),

              _buildAIInsightsCard(),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    _log('Building dashboard.');

    if (_isLoading) {
      return _buildLoadingView();
    }

    if (_errorMessage != null) {
      return _buildErrorView();
    }

    return _buildDashboard();
  }
}