import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'accounts_screen.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _syncCalendar = false;
  bool _notificationsEnabled = true;
  final DeviceCalendarPlugin _deviceCalendarPlugin = DeviceCalendarPlugin();
  final AuthService _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _syncCalendar = prefs.getBool('sync_calendar') ?? false;
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
    });
  }

  Future<void> _toggleSync(bool value) async {
    if (value) {
      try {
        var permissionsGranted = await _deviceCalendarPlugin.hasPermissions();
        if (permissionsGranted.isSuccess && !(permissionsGranted.data ?? false)) {
          permissionsGranted = await _deviceCalendarPlugin.requestPermissions();
          if (!permissionsGranted.isSuccess ||
              !(permissionsGranted.data ?? false)) {
            return;
          }
        }
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sync_calendar', value);
    if (!mounted) return;
    setState(() => _syncCalendar = value);
  }

  Future<void> _toggleNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);
    if (!mounted) return;
    setState(() => _notificationsEnabled = value);
  }

  Future<void> _editServerUrl() async {
    final controller = TextEditingController(text: ApiConfig.baseUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Laravel Backend-URL'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'API-URL',
                hintText: 'http://mail-clone-backend.test/api',
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Laragon (.test)'),
                  onPressed: () => controller.text = ApiConfig.localLaragonUrl,
                ),
                ActionChip(
                  label: const Text('Localhost :8000'),
                  onPressed: () => controller.text = ApiConfig.localArtisanUrl,
                ),
                ActionChip(
                  label: const Text('Remote'),
                  onPressed: () => controller.text = ApiConfig.defaultBaseUrl,
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (saved != null && mounted) {
      await ApiConfig.setBaseUrl(saved);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backend-URL aktualisiert: ${ApiConfig.baseUrl}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Abmelden?'),
        content: const Text('Möchtest du dich wirklich abmelden?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Abmelden',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    await _authService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Einstellungen',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _sectionTitle('Konto & Backend'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.people_alt_outlined),
                      title: const Text('E-Mail-Konten'),
                      subtitle: const Text('IMAP & SMTP Konten verwalten'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AccountsScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.dns_outlined),
                      title: const Text('Backend-Server'),
                      subtitle: Text(
                        ApiConfig.baseUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.edit_outlined, size: 20),
                      onTap: _editServerUrl,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _sectionTitle('Darstellung & Synchronisation'),
              Card(
                child: Column(
                  children: [
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: themeNotifier,
                      builder: (context, mode, _) {
                        final isDarkMode = mode == ThemeMode.dark;
                        return SwitchListTile(
                          secondary: const Icon(Icons.dark_mode_outlined),
                          title: const Text('Dunkler Modus'),
                          subtitle: const Text('Obsidian-Slate Dark Theme'),
                          value: isDarkMode,
                          onChanged: (value) => setThemeMode(
                            value ? ThemeMode.dark : ThemeMode.light,
                          ),
                          activeThumbColor: AppColors.primary,
                        );
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.calendar_month_outlined),
                      title: const Text('Kalender synchronisieren'),
                      subtitle: const Text('Lokale Termine in der App anzeigen'),
                      value: _syncCalendar,
                      onChanged: _toggleSync,
                      activeThumbColor: AppColors.primary,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_outlined),
                      title: const Text('Benachrichtigungen'),
                      value: _notificationsEnabled,
                      onChanged: _toggleNotifications,
                      activeThumbColor: AppColors.primary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.danger,
                  ),
                  title: const Text(
                    'Abmelden',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: _logout,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: Colors.grey,
        ),
      ),
    );
  }
}
