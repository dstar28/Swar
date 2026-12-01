import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/practice_progress_store.dart';
import '../services/user_identity.dart';
import '../widgets/bottom_nav.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool darkMode = false;

  static const bg = Color(0xFFFAF7EF);
  static const card = Color(0xFFFFFDF8);
  static const blue = Color(0xFF354A82);
  static const brown = Color(0xFF4D4033);
  static const gold = Color(0xFFE7A13B);
  static const border = Color(0xFFE7DECD);

  @override
  Widget build(BuildContext context) {
    final progressStore = PracticeProgressStore.instance;
    return FutureBuilder<void>(
      future: progressStore.load(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: bg,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load your practice progress: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: bg,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return AnimatedBuilder(
          animation: progressStore,
          builder: (context, _) =>
              _buildProfile(context, progressStore.progress),
        );
      },
    );
  }

  Widget _buildProfile(BuildContext context, PracticeProgress progress) {
    final accuracy = progress.averageAccuracy;
    final user = Supabase.instance.client.auth.currentUser;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'परिचयः',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: brown,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Your learner profile',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 20),
              _profileCard(
                name: currentUserDisplayName(),
                email: user?.email ?? 'Email unavailable',
              ),
              const SizedBox(height: 20),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.65,
                children: [
                  _MetricCard(
                    value: accuracy == null ? '—' : '${accuracy.round()}%',
                    label: 'Average pronunciation score',
                    highlighted: true,
                  ),
                  _MetricCard(
                    value: '${progress.attemptCount}',
                    label: 'Evaluated attempts',
                  ),
                  _MetricCard(
                    value: '${progress.completedExercises}',
                    label: 'Exercises practiced',
                  ),
                  _MetricCard(
                    value: '${progress.wordsPracticed}',
                    label: 'Words practiced',
                  ),
                ],
              ),
              const SizedBox(height: 26),
              const _SectionHeader(
                deva: 'साप्ताहिक अभ्यासः',
                english: 'Practice this week',
              ),
              _weeklyActivity(progress),
              const SizedBox(height: 28),
              const _SectionHeader(deva: 'सेटिंग्स', english: 'Settings'),
              _settings(),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.center,
                child: TextButton.icon(
                  onPressed: _signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF9B3D32),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const BottomNav(currentIndex: 4),
    );
  }

  Widget _profileCard({required String name, required String email}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: blue,
            child: Text(
              userAvatarInitial(name),
              style: const TextStyle(
                fontSize: 29,
                color: gold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: brown,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'स्वर-साधक · Sanskrit learner',
                  style: TextStyle(fontSize: 13, color: blue),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weeklyActivity(PracticeProgress progress) {
    const weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final days = progress.lastSevenDays;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: days.map((day) {
              final active = progress.attemptsOn(day) > 0;
              return Column(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: active
                        ? const Color(0xFFE7A13B)
                        : const Color(0xFFEFEAE0),
                    child: Icon(
                      active ? Icons.check_rounded : Icons.circle_outlined,
                      size: 17,
                      color: active ? brown : Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    weekdayLabels[day.weekday - 1],
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${progress.activeDaysThisWeek} active days',
                style: const TextStyle(fontSize: 12, color: brown),
              ),
              Text(
                '${progress.totalPracticeMinutes} recorded min',
                style: const TextStyle(fontSize: 12, color: brown),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settings() {
    return Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          const _SettingRow(
            icon: Icons.notifications_none,
            label: 'Notifications',
            value: 'Daily at 7:00',
          ),
          const _SettingRow(
            icon: Icons.volume_up_outlined,
            label: 'Audio settings',
            value: 'Slow playback',
          ),
          const _SettingRow(
            icon: Icons.language,
            label: 'Language',
            value: 'English + संस्कृतम्',
          ),
          _SettingRow(
            icon: Icons.dark_mode_outlined,
            label: 'Dark mode',
            value: '',
            trailing: Switch(
              value: darkMode,
              onChanged: (value) => setState(() => darkMode = value),
              activeThumbColor: gold,
            ),
          ),
          const _SettingRow(
            icon: Icons.accessibility_new,
            label: 'Accessibility',
            value: 'Large text · captions on',
          ),
        ],
      ),
    );
  }

  Future<void> _signOut() async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You can sign in again at any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (shouldSignOut != true || !mounted) return;

    try {
      await Supabase.instance.client.auth.signOut();
      if (mounted) {
        await PracticeProgressStore.instance.load();
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to sign out: ${error.message}')),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Unable to sign out: $error')));
      }
    }
  }
}

class _MetricCard extends StatelessWidget {
  static const card = Color(0xFFFFFDF8);

  const _MetricCard({
    required this.value,
    required this.label,
    this.highlighted = false,
  });

  final String value;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlighted ? const Color(0xFF354A82) : card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: highlighted ? Colors.transparent : const Color(0xFFE7DECD),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w600,
              color: highlighted ? Colors.white : const Color(0xFF4D4033),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: highlighted ? Colors.white70 : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.deva, required this.english});

  final String deva;
  final String english;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      child: Row(
        children: [
          const Text(
            '◇',
            style: TextStyle(color: Color(0xFFE7A13B), fontSize: 17),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                deva,
                style: const TextStyle(fontSize: 17, color: Color(0xFF4D4033)),
              ),
              Text(
                english.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.2,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE7DECD))),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F0E8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: Colors.grey),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Color(0xFF4D4033)),
            ),
          ),
          if (trailing != null)
            trailing!
          else
            Text(
              value,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
        ],
      ),
    );
  }
}
