import 'package:chessverse_ai/core/app_ui_localizations.dart';
import 'package:flutter/material.dart';

import '../../auth/data/auth_api.dart';
import '../../auth/data/auth_session_store.dart';

class DeviceSessionsScreen extends StatefulWidget {
  const DeviceSessionsScreen({super.key});

  @override
  State<DeviceSessionsScreen> createState() => _DeviceSessionsScreenState();
}

class _DeviceSessionsScreenState extends State<DeviceSessionsScreen> {
  static const AuthApi _api = AuthApi();
  static const AuthSessionStore _store = AuthSessionStore();
  StoredAuthSession? _session;
  List<Map<String, dynamic>> _devices = <Map<String, dynamic>>[];
  bool _loading = true;
  bool _actionPending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final StoredAuthSession? session = await _store.read();
      if (session == null) {
        throw const AuthApiException('Sign in to manage devices.');
      }
      final List<Map<String, dynamic>> devices = await _api.sessions(
        session.token,
      );
      if (!mounted) return;
      setState(() {
        _session = session;
        _devices = devices;
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _changeSessions({String? deviceId}) async {
    final StoredAuthSession? session = _session;
    if (session == null || _actionPending) return;
    setState(() => _actionPending = true);
    try {
      if (deviceId != null) {
        await _api.revokeSession(session.token, deviceId);
        if (mounted) await _load();
      } else {
        await _api.logoutAll(session.token);
        final current = await _store.read(allowRefresh: true);
        if (current != null && current.token != session.token) {
          if (mounted) await _load();
          return;
        }
        await _store.clearSession();
        if (mounted) Navigator.pop(context, true);
      }
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: UiText(
            error is AuthApiException
                ? error.statusCode == 401
                      ? 'Your session has expired. Please sign in again.'
                      : error.message
                : 'Could not sign out devices. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _actionPending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const UiText('Devices & sessions')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(child: Text(_error!))
        : ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              const UiText(
                'Signed-in devices',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const UiText('Remove any device you no longer recognize.'),
              const SizedBox(height: 16),
              for (final Map<String, dynamic> device in _devices)
                Card(
                  child: ListTile(
                    leading: Icon(
                      device['current'] == true
                          ? Icons.smartphone_rounded
                          : Icons.devices_rounded,
                    ),
                    title: Text(
                      device['deviceName'] as String? ?? 'Unknown device',
                    ),
                    subtitle: Text(
                      device['current'] == true
                          ? 'This device'
                          : 'Last active ${device['lastUsedAt'] ?? 'unknown'}',
                    ),
                    trailing: device['current'] == true
                        ? const Icon(Icons.verified_user_rounded)
                        : IconButton(
                            tooltip: uiText(context, 'Sign out device'),
                            icon: const Icon(Icons.logout_rounded),
                            onPressed: _actionPending
                                ? null
                                : () => _changeSessions(
                                    deviceId: device['id'] as String,
                                  ),
                          ),
                  ),
                ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _actionPending ? null : _changeSessions,
                icon: const Icon(Icons.phonelink_erase_rounded),
                label: const UiActionText('Sign out on all devices'),
              ),
            ],
          ),
  );
}
