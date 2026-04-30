import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../services/watch_service.dart';
import '../services/garmin_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _useKm = true;
  bool _loading = true;

  // Connected devices state
  bool _watchPaired    = false;
  bool _garminConnected = false;
  bool _garminLoading  = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadDeviceStatus();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _useKm = prefs.getBool('use_km') ?? true;
        _loading = false;
      });
    }
  }

  Future<void> _loadDeviceStatus() async {
    final paired  = Platform.isIOS ? await WatchService.isPaired : false;
    final garmin  = (await GarminService.status())['connected'] as bool? ?? false;
    if (mounted) setState(() { _watchPaired = paired; _garminConnected = garmin; });
  }

  Future<void> _setUseKm(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_km', value);
    setState(() => _useKm = value);
  }

  Future<void> _connectGarmin() async {
    setState(() => _garminLoading = true);
    try {
      await GarminService.connect();
      // Give the user time to authorise in browser, then refresh status
      await Future.delayed(const Duration(seconds: 3));
      await _loadDeviceStatus();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _garminLoading = false);
    }
  }

  Future<void> _disconnectGarmin() async {
    await GarminService.disconnect();
    if (mounted) setState(() => _garminConnected = false);
  }

  Future<void> _syncGarmin() async {
    setState(() => _garminLoading = true);
    try {
      await GarminService.syncWorkouts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Workouts pushed to Garmin Connect ✓'),
          backgroundColor: Color(0xFF4CAF50),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _garminLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Settings',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SectionHeader('Units'),
                _SettingCard(
                  child: Row(children: [
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Distance Unit',
                            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500)),
                        SizedBox(height: 3),
                        Text('Choose how distances are displayed',
                            style: TextStyle(color: Colors.white38, fontSize: 12)),
                      ]),
                    ),
                    _UnitToggle(
                      useKm: _useKm,
                      onChanged: _setUseKm,
                    ),
                  ]),
                ),

                const SizedBox(height: 24),
                _SectionHeader('Connected Devices'),

                // ── Apple Watch ────────────────────────────────────────────
                if (Platform.isIOS) ...[
                  _SettingCard(
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(Icons.watch, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Apple Watch',
                              style: TextStyle(color: Colors.white, fontSize: 15,
                                  fontWeight: FontWeight.w500)),
                          const SizedBox(height: 2),
                          Text(
                            _watchPaired ? 'Watch paired — workouts sync automatically' : 'No watch paired',
                            style: TextStyle(
                                color: _watchPaired ? Colors.green : Colors.white38,
                                fontSize: 12),
                          ),
                        ]),
                      ),
                      Icon(
                        _watchPaired ? Icons.check_circle : Icons.radio_button_unchecked,
                        color: _watchPaired ? Colors.green : Colors.white24,
                        size: 20,
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                ],

                // ── Garmin Connect ─────────────────────────────────────────
                _SettingCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1A2E),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(Icons.directions_run,
                            color: Color(0xFF00B4D8), size: 20),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Garmin Connect',
                              style: TextStyle(color: Colors.white, fontSize: 15,
                                  fontWeight: FontWeight.w500)),
                          const SizedBox(height: 2),
                          Text(
                            _garminConnected
                                ? 'Connected — training plan syncs to Garmin'
                                : 'Not connected',
                            style: TextStyle(
                                color: _garminConnected
                                    ? Colors.green
                                    : Colors.white38,
                                fontSize: 12),
                          ),
                        ]),
                      ),
                      if (_garminLoading)
                        const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Icon(
                          _garminConnected ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: _garminConnected ? Colors.green : Colors.white24,
                          size: 20,
                        ),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      if (!_garminConnected)
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _garminLoading ? null : _connectGarmin,
                            icon: const Icon(Icons.link, size: 16),
                            label: const Text('Connect Garmin'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        )
                      else ...[
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _garminLoading ? null : _syncGarmin,
                            icon: const Icon(Icons.sync, size: 16),
                            label: const Text('Sync Plan Now'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _disconnectGarmin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                          ),
                          child: const Text('Disconnect'),
                        ),
                      ],
                    ]),
                  ]),
                ),

                // ── Samsung note ───────────────────────────────────────────
                const SizedBox(height: 10),
                _SettingCard(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A2E),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(Icons.watch_outlined,
                          color: Color(0xFF1428A0), size: 20),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Samsung / Wear OS',
                            style: TextStyle(color: Colors.white, fontSize: 15,
                                fontWeight: FontWeight.w500)),
                        SizedBox(height: 2),
                        Text(
                          'Samsung Galaxy Watch integration requires Android. '
                          'On Android, runs recorded on Wear OS sync via Health Connect.',
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      ]),
                    ),
                  ]),
                ),

                const SizedBox(height: 24),
                _SectionHeader('About'),
                _SettingCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _InfoRow('Version', '1.0.0'),
                    const Divider(color: AppColors.border, height: 20),
                    _InfoRow('Build', 'MVP Beta'),
                    const Divider(color: AppColors.border, height: 20),
                    _InfoRow('Backend', 'ASP.NET Core 9.0'),
                  ]),
                ),
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(title,
            style: const TextStyle(
                color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600,
                letterSpacing: 0.8)),
      );
}

class _SettingCard extends StatelessWidget {
  final Widget child;
  const _SettingCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );
}

class _UnitToggle extends StatelessWidget {
  final bool useKm;
  final ValueChanged<bool> onChanged;
  const _UnitToggle({required this.useKm, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _ToggleBtn(label: 'km', selected: useKm, onTap: () => onChanged(true)),
        _ToggleBtn(label: 'mi', selected: !useKm, onTap: () => onChanged(false)),
      ]),
    );
  }
}

class _ToggleBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ToggleBtn({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(label,
              style: TextStyle(
                color: selected ? Colors.black : Colors.white54,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              )),
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) => Row(children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 14)),
        const Spacer(),
        Text(value, style: const TextStyle(color: Colors.white70, fontSize: 14)),
      ]);
}
