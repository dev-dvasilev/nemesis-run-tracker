import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/training_plan_api.dart';
import '../services/watch_service.dart';
import '../utils/format.dart';
import '../widgets/shared/app_bottom_nav.dart';

class TrainingPlanScreen extends StatefulWidget {
  const TrainingPlanScreen({super.key});

  @override
  State<TrainingPlanScreen> createState() => _TrainingPlanScreenState();
}

class _TrainingPlanScreenState extends State<TrainingPlanScreen> {
  final _api = TrainingPlanApi();
  TrainingPlanDto? _plan;
  bool _loading = true;
  bool _creating = false;
  int _selectedWeek = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final plan = await _api.getActivePlan();
      if (mounted) {
        setState(() {
          _plan = plan;
          _selectedWeek = plan?.currentWeek ?? 1;
        });
      }
      _syncTodayWorkoutToWatch(plan);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _syncTodayWorkoutToWatch(TrainingPlanDto? plan) {
    if (plan == null) { WatchService.clearWorkout(); return; }
    final todayDow = DateTime.now().weekday; // 1=Mon … 7=Sun
    final todayWorkout = plan.workoutsForWeek(plan.currentWeek)
        .where((w) => !w.isCompleted && w.dayOfWeek == todayDow)
        .firstOrNull;
    if (todayWorkout == null) {
      WatchService.clearWorkout();
    } else {
      WatchService.sendTodayWorkout(
        type:        todayWorkout.workoutType,
        distanceKm:  todayWorkout.targetDistanceMeters / 1000.0,
        pace:        todayWorkout.paceLabel ?? '',
        description: todayWorkout.description,
      );
    }
  }

  Future<void> _createPlan({
    required int goalType,
    required DateTime raceDate,
    required List<int> runDays,
    required int experienceLevel,
    required double weeklyBaseKm,
  }) async {
    setState(() => _creating = true);
    try {
      final plan = await _api.createPlan(
        goalType:        goalType,
        raceDate:        raceDate,
        runDays:         runDays,
        experienceLevel: experienceLevel,
        weeklyBaseKm:    weeklyBaseKm,
      );
      setState(() { _plan = plan; _selectedWeek = 1; });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _adaptPlan() async {
    setState(() => _creating = true);
    try {
      final result = await _api.adaptPlan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result.message),
        backgroundColor:
            result.changed ? const Color(0xFF4CAF50) : AppColors.card,
        duration: const Duration(seconds: 4),
      ));
      if (result.changed) await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not adapt plan: $e'),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _deletePlan() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Delete Plan?', style: TextStyle(color: Colors.white)),
        content: const Text('This will delete your current plan and all progress.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    await _api.deleteActivePlan();
    setState(() => _plan = null);
  }

  Future<void> _toggleWorkout(PlannedWorkoutDto w) async {
    if (w.isCompleted || _plan == null) return;

    // Show RPE rating sheet first
    final rating = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _RpeSheet(workoutType: w.workoutType),
    );

    if (!mounted) return;
    try {
      await _api.completeWorkout(
        planId: _plan!.id,
        workoutId: w.id,
        feelingRating: rating,
      );
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _loading || _creating
            ? const Center(child: CircularProgressIndicator())
            : _plan == null
                ? _PlanSetupWizard(onSelect: _createPlan)
                : _PlanView(
                    plan: _plan!,
                    selectedWeek: _selectedWeek,
                    onWeekChanged: (w) => setState(() => _selectedWeek = w),
                    onToggleWorkout: _toggleWorkout,
                    onDelete: _deletePlan,
                    onAdapt: _adaptPlan,
                  ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 0,
        onTabSelected: (i) {
          const routes = ['/home', '/feed', '/runs', '/crowns', '/profile'];
          if (i != 0) Navigator.pushReplacementNamed(context, routes[i]);
        },
      ),
    );
  }
}

// ── Plan Setup Wizard ─────────────────────────────────────────────────────────

typedef _OnPlanSelect = void Function({
  required int goalType,
  required DateTime raceDate,
  required List<int> runDays,
  required int experienceLevel,
  required double weeklyBaseKm,
});

class _PlanSetupWizard extends StatefulWidget {
  final _OnPlanSelect onSelect;
  const _PlanSetupWizard({required this.onSelect});

  @override
  State<_PlanSetupWizard> createState() => _PlanSetupWizardState();
}

class _PlanSetupWizardState extends State<_PlanSetupWizard> {
  final _pageCtrl = PageController();
  int _step = 0;

  // Answers
  int?        _goalType;
  DateTime?   _raceDate;
  final Set<int> _selectedDays = {1, 3, 5, 7}; // 1=Mon … 7=Sun
  int         _experienceLevel = 1;
  double      _weeklyBaseKm    = 20;

  static const _goals = [
    (label: '5K',            icon: Icons.looks_one,    desc: 'Short & fast — great for beginners and speed-focused runners'),
    (label: '10K',           icon: Icons.looks_two,    desc: 'Classic distance — build your aerobic base and push your pace'),
    (label: 'Half Marathon', icon: Icons.looks_3,      desc: 'The sweet spot — serious training without full marathon demands'),
    (label: 'Full Marathon', icon: Icons.emoji_events, desc: 'The ultimate challenge — demands dedication, patience and consistency'),
  ];

  static const _expLabels = ['Beginner', 'Intermediate', 'Advanced'];
  static const _expDescs  = [
    'New to running or returning after a long break',
    'Running regularly for 6+ months with some race experience',
    'Competitive runner with multiple races and structured training',
  ];

  int get _weeksToRace =>
      _raceDate != null ? (_raceDate!.difference(DateTime.now()).inDays / 7).floor() : 0;

  void _next() {
    if (_step < 3) {
      _pageCtrl.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      setState(() => _step++);
    } else {
      widget.onSelect(
        goalType:        _goalType!,
        raceDate:        _raceDate!,
        runDays:         _selectedDays.toList()..sort(),
        experienceLevel: _experienceLevel,
        weeklyBaseKm:    _weeklyBaseKm,
      );
    }
  }

  void _back() {
    if (_step > 0) {
      _pageCtrl.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      setState(() => _step--);
    }
  }

  bool get _canAdvance => switch (_step) {
        0 => _goalType != null,
        1 => _raceDate != null,
        2 => _selectedDays.length >= 3 && _selectedDays.length <= 6,
        _ => true,
      };

  Future<void> _pickDate() async {
    final now    = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 90)),
      firstDate:   now.add(const Duration(days: 14)),
      lastDate:    now.add(const Duration(days: 730)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.dark(primary: AppColors.accent)),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _raceDate = picked);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      // ── Progress indicator ──────────────────────────────────────────────
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (_step > 0)
              GestureDetector(
                onTap: _back,
                child: const Icon(Icons.arrow_back_ios, color: Colors.white54, size: 18),
              ),
            if (_step > 0) const SizedBox(width: 8),
            Text('Step ${_step + 1} of 4',
                style: const TextStyle(color: Colors.white38, fontSize: 12)),
            const Spacer(),
            Text('${(_step + 1) * 25}%',
                style: const TextStyle(color: AppColors.accent, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (_step + 1) / 4,
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation(AppColors.accent),
              minHeight: 4,
            ),
          ),
        ]),
      ),

      // ── Pages ────────────────────────────────────────────────────────────
      Expanded(
        child: PageView(
          controller: _pageCtrl,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _buildGoalStep(),
            _buildDateStep(),
            _buildDaysStep(),
            _buildProfileStep(),
          ],
        ),
      ),

      // ── Next / Generate button ────────────────────────────────────────────
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: ElevatedButton(
          onPressed: _canAdvance ? _next : null,
          style: ElevatedButton.styleFrom(disabledBackgroundColor: AppColors.border),
          child: Text(
            _step < 3 ? 'Continue' : 'Generate My Plan',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
    ]);
  }

  // ── Step 1: Goal ────────────────────────────────────────────────────────────

  Widget _buildGoalStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('What are you training for?',
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Choose your race goal', style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 20),
        ...List.generate(_goals.length, (i) {
          final g        = _goals[i];
          final selected = _goalType == i;
          return GestureDetector(
            onTap: () => setState(() => _goalType = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: selected ? AppColors.accent.withAlpha(22) : AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: selected ? AppColors.accent : AppColors.border,
                    width: selected ? 1.5 : 1),
              ),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (selected ? AppColors.accent : Colors.white24).withAlpha(28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(g.icon,
                      color: selected ? AppColors.accent : Colors.white38, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.label,
                        style: TextStyle(
                            color: selected ? Colors.white : Colors.white70,
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text(g.desc,
                        style: const TextStyle(color: Colors.white38, fontSize: 11)),
                  ]),
                ),
                if (selected)
                  const Icon(Icons.check_circle, color: AppColors.accent, size: 20),
              ]),
            ),
          );
        }),
      ]),
    );
  }

  // ── Step 2: Race date ────────────────────────────────────────────────────────

  Widget _buildDateStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text("When's your race?",
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Pick your race date so we can build the right plan length',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 24),

        GestureDetector(
          onTap: _pickDate,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: _raceDate != null ? AppColors.accent : AppColors.border,
                  width: _raceDate != null ? 1.5 : 1),
            ),
            child: Row(children: [
              Icon(Icons.calendar_today,
                  color: _raceDate != null ? AppColors.accent : Colors.white38, size: 20),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  _raceDate != null ? formatDate(_raceDate!) : 'Tap to pick race date',
                  style: TextStyle(
                      color: _raceDate != null ? Colors.white : Colors.white38,
                      fontSize: 15, fontWeight: FontWeight.w600),
                ),
                if (_raceDate != null)
                  Text('$_weeksToRace weeks of training',
                      style: const TextStyle(color: AppColors.accent, fontSize: 12)),
              ]),
            ]),
          ),
        ),

        if (_raceDate != null) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.accent.withAlpha(50)),
            ),
            child: Row(children: [
              const Icon(Icons.info_outline, color: AppColors.accent, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _weeksToRace >= 12
                      ? 'Great! $_weeksToRace weeks gives plenty of time to build fitness safely.'
                      : _weeksToRace >= 6
                          ? '$_weeksToRace weeks is enough for a focused training block. We\'ll make it count!'
                          : 'Less than 6 weeks — the plan will focus on race prep and sharpening.',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  // ── Step 3: Run days picker ──────────────────────────────────────────────────

  static const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  Widget _buildDaysStep() {
    final count = _selectedDays.length;
    final tooFew  = count < 3;
    final tooMany = count > 6;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Which days can you run?',
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Select 3–6 days — we\'ll build your schedule around them',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 28),

        // Day pills
        Wrap(
          spacing: 10, runSpacing: 10,
          children: List.generate(7, (i) {
            final day      = i + 1; // 1=Mon … 7=Sun
            final selected = _selectedDays.contains(day);
            return GestureDetector(
              onTap: () {
                setState(() {
                  if (selected) {
                    if (_selectedDays.length > 3) _selectedDays.remove(day);
                  } else {
                    if (_selectedDays.length < 6) _selectedDays.add(day);
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 72, height: 64,
                decoration: BoxDecoration(
                  color: selected ? AppColors.accent.withAlpha(22) : AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: selected ? AppColors.accent : AppColors.border,
                      width: selected ? 1.5 : 1),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(_dayNames[i],
                        style: TextStyle(
                            color: selected ? AppColors.accent : Colors.white54,
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    if (selected)
                      const SizedBox(height: 4),
                    if (selected)
                      Container(
                        width: 6, height: 6,
                        decoration: const BoxDecoration(
                            color: AppColors.accent, shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
            );
          }),
        ),

        const SizedBox(height: 20),

        // Validation hint
        if (tooFew || tooMany)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withAlpha(20),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.withAlpha(60)),
            ),
            child: Row(children: [
              const Icon(Icons.warning_amber, color: Colors.redAccent, size: 16),
              const SizedBox(width: 8),
              Text(tooFew ? 'Select at least 3 days' : 'Maximum 6 days',
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            ]),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.event_available, color: AppColors.accent, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$count days/week — ${_selectedDays.map((d) => _dayNames[d - 1]).join(', ')}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  // ── Step 4: Profile ──────────────────────────────────────────────────────────

  Widget _buildProfileStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Tell us about yourself',
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('This personalises your paces and starting volume',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 24),

        // Experience level
        const Text('Experience level',
            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        ...List.generate(3, (i) {
          final selected = _experienceLevel == i;
          return GestureDetector(
            onTap: () => setState(() => _experienceLevel = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: selected ? AppColors.accent.withAlpha(22) : AppColors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: selected ? AppColors.accent : AppColors.border,
                    width: selected ? 1.5 : 1),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_expLabels[i],
                        style: TextStyle(
                            color: selected ? Colors.white : Colors.white70,
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(_expDescs[i],
                        style: const TextStyle(color: Colors.white38, fontSize: 11)),
                  ]),
                ),
                if (selected)
                  const Icon(Icons.check_circle, color: AppColors.accent, size: 18),
              ]),
            ),
          );
        }),

        const SizedBox(height: 20),

        // Current weekly mileage
        Row(children: [
          const Text('Current weekly distance',
              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text('${_weeklyBaseKm.round()} km/week',
              style: const TextStyle(color: AppColors.accent, fontSize: 14,
                  fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 4),
        const Text('How much are you running now (on average)?',
            style: TextStyle(color: Colors.white38, fontSize: 12)),
        const SizedBox(height: 12),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: AppColors.accent,
            inactiveTrackColor: AppColors.border,
            thumbColor: AppColors.accent,
            overlayColor: AppColors.accent.withAlpha(30),
            trackHeight: 4,
          ),
          child: Slider(
            value: _weeklyBaseKm,
            min: 0, max: 80, divisions: 16,
            onChanged: (v) => setState(() => _weeklyBaseKm = v),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: const [
          Text('0 km', style: TextStyle(color: Colors.white38, fontSize: 11)),
          Text('20 km', style: TextStyle(color: Colors.white38, fontSize: 11)),
          Text('40 km', style: TextStyle(color: Colors.white38, fontSize: 11)),
          Text('60 km', style: TextStyle(color: Colors.white38, fontSize: 11)),
          Text('80 km', style: TextStyle(color: Colors.white38, fontSize: 11)),
        ]),

        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.accent.withAlpha(50))),
          child: Row(children: [
            const Icon(Icons.auto_fix_high, color: AppColors.accent, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _weeklyBaseKm < 10
                    ? 'Your plan will start gently and build from scratch — perfect for beginners.'
                    : _weeklyBaseKm < 30
                        ? 'Your plan starts from your current base and builds progressively.'
                        : 'Great base! Your plan jumps straight into higher volume training.',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ── Plan View ─────────────────────────────────────────────────────────────────

class _PlanView extends StatelessWidget {
  final TrainingPlanDto plan;
  final int selectedWeek;
  final ValueChanged<int> onWeekChanged;
  final ValueChanged<PlannedWorkoutDto> onToggleWorkout;
  final VoidCallback onDelete;
  final VoidCallback onAdapt;

  const _PlanView({
    required this.plan,
    required this.selectedWeek,
    required this.onWeekChanged,
    required this.onToggleWorkout,
    required this.onDelete,
    required this.onAdapt,
  });

  int get _daysToRace =>
      plan.raceDate.difference(DateTime.now()).inDays.clamp(0, 9999);

  @override
  Widget build(BuildContext context) {
    final workouts = plan.workoutsForWeek(selectedWeek);

    return Column(children: [
      // Header
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(plan.goalLabel,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold)),
            Text('$_daysToRace days to race day',
                style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ]),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.auto_fix_high, color: AppColors.accent),
            tooltip: 'Adapt plan to my performance',
            onPressed: onAdapt,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.white38),
            onPressed: onDelete,
          ),
        ]),
      ),

      // Progress bar
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Week ${plan.currentWeek} of ${plan.totalWeeks}',
                style: const TextStyle(color: Colors.white54, fontSize: 12)),
            Text(
              '${(plan.currentWeek / plan.totalWeeks.clamp(1, 999) * 100).round()}%',
              style: const TextStyle(color: AppColors.accent, fontSize: 12),
            ),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: plan.currentWeek / plan.totalWeeks.clamp(1, 999),
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation(AppColors.accent),
              minHeight: 6,
            ),
          ),
        ]),
      ),

      // Week selector
      const SizedBox(height: 14),
      SizedBox(
        height: 40,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: plan.totalWeeks,
          itemBuilder: (ctx, i) {
            final w = i + 1;
            final isCurrent = w == plan.currentWeek;
            final isSelected = w == selectedWeek;
            return GestureDetector(
              onTap: () => onWeekChanged(w),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.accent : AppColors.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: isCurrent && !isSelected
                          ? AppColors.accent
                          : AppColors.border),
                ),
                child: Text('W$w',
                    style: TextStyle(
                        color: isSelected ? Colors.black : Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ),
            );
          },
        ),
      ),

      // Workouts list
      Expanded(
        child: workouts.isEmpty
            ? const Center(
                child: Text('Rest week', style: TextStyle(color: Colors.white38)))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                itemCount: workouts.length,
                itemBuilder: (_, i) => _WorkoutTile(
                  workout: workouts[i],
                  planId: plan.id,
                  onTap: () => onToggleWorkout(workouts[i]),
                ),
              ),
      ),
    ]);
  }
}

class _WorkoutTile extends StatelessWidget {
  final PlannedWorkoutDto workout;
  final String planId;
  final VoidCallback onTap;
  const _WorkoutTile({required this.workout, required this.planId, required this.onTap});

  Color get _typeColor {
    switch (workout.workoutType) {
      case 'EasyRun':   return const Color(0xFF4CAF50);
      case 'TempoRun':  return const Color(0xFFFF9800);
      case 'LongRun':   return const Color(0xFF2196F3);
      case 'Intervals': return const Color(0xFFE91E63);
      case 'StrideRun': return const Color(0xFF9C27B0);
      case 'Race':      return AppColors.accent;
      default:          return Colors.white38;
    }
  }

  String get _typeLabel {
    switch (workout.workoutType) {
      case 'EasyRun':   return 'Easy';
      case 'TempoRun':  return 'Tempo';
      case 'LongRun':   return 'Long Run';
      case 'Intervals': return 'Intervals';
      case 'StrideRun': return 'Strides';
      case 'Race':      return 'RACE DAY';
      case 'Rest':      return 'Rest';
      default:          return workout.workoutType;
    }
  }

  void _startRun(BuildContext context) {
    Navigator.pushNamed(context, '/start-run', arguments: {
      'targetDistanceMeters': workout.targetDistanceMeters,
      'workoutId': workout.id,
      'planId': planId,
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = workout.isCompleted;
    final canStart = !done && workout.workoutType != 'Race';

    final tile = Opacity(
      opacity: done ? 0.55 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: done ? AppColors.border : _typeColor.withAlpha(80)),
        ),
        child: Row(children: [
          // Day badge
          SizedBox(
            width: 38,
            child: Column(children: [
              Text(workout.dayName,
                  style: const TextStyle(color: Colors.white38, fontSize: 11)),
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 6, height: 6,
                decoration: BoxDecoration(color: _typeColor, shape: BoxShape.circle),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _typeColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(_typeLabel,
                      style: TextStyle(
                          color: _typeColor, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 8),
                Text(workout.distanceLabel,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                if (workout.paceLabel != null) ...[
                  const SizedBox(width: 6),
                  Text('@ ${workout.paceLabel}',
                      style: const TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ]),
              const SizedBox(height: 5),
              Text(workout.description,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              if (canStart) ...[
                const SizedBox(height: 6),
                Text('← swipe to start',
                    style: TextStyle(
                        color: AppColors.accent.withAlpha(140), fontSize: 10)),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          done
              ? const Icon(Icons.check_circle, color: Color(0xFF4CAF50), size: 22)
              : GestureDetector(
                  onTap: onTap,
                  child: const Icon(Icons.radio_button_unchecked,
                      color: Colors.white24, size: 22),
                ),
        ]),
      ),
    );

    if (!canStart) return tile;

    return Dismissible(
      key: ValueKey('swipe_${workout.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        _startRun(context);
        return false; // don't remove the tile
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.accent.withAlpha(40),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.accent),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        child: const Row(children: [
          Icon(Icons.play_arrow_rounded, color: AppColors.accent, size: 28),
          SizedBox(width: 8),
          Text('Start Run', style: TextStyle(
              color: AppColors.accent, fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      ),
      child: tile,
    );
  }
}

// ── RPE rating sheet ──────────────────────────────────────────────────────────

class _RpeSheet extends StatelessWidget {
  final String workoutType;
  const _RpeSheet({required this.workoutType});

  static const _ratings = [
    (value: 1, emoji: '😰', label: 'Too hard',   sub: 'Struggled to finish'),
    (value: 2, emoji: '😤', label: 'Hard',        sub: 'Tough but done'),
    (value: 3, emoji: '😊', label: 'Just right',  sub: 'Felt perfect'),
    (value: 4, emoji: '😄', label: 'Easy',        sub: 'Could have done more'),
    (value: 5, emoji: '😎', label: 'Too easy',    sub: 'Barely felt it'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 16),
        const Text('How did it go?',
            style: TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('Rate your $workoutType effort',
            style: const TextStyle(color: Colors.white38, fontSize: 13)),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: _ratings.map((r) => GestureDetector(
            onTap: () => Navigator.pop(context, r.value),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(r.emoji, style: const TextStyle(fontSize: 32)),
              const SizedBox(height: 6),
              Text(r.label,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
              Text(r.sub,
                  style: const TextStyle(color: Colors.white38, fontSize: 9),
                  textAlign: TextAlign.center),
            ]),
          )).toList(),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Skip', style: TextStyle(color: Colors.white38)),
        ),
      ]),
    );
  }
}
