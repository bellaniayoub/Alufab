/// Optional biometric / device-credential app lock screen.
library;

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class BiometricGateScreen extends StatefulWidget {
  const BiometricGateScreen({super.key});

  @override
  State<BiometricGateScreen> createState() => _BiometricGateScreenState();
}

class _BiometricGateScreenState extends State<BiometricGateScreen> {
  final _auth = LocalAuthentication();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  Future<void> _authenticate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final l10n = AppL10n.of(context);
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) {
        if (mounted) context.read<AppState>().setUnlocked(true);
        return;
      }
      final ok = await _auth.authenticate(
        localizedReason: l10n.t('biometric_unlock'),
        biometricOnly: false,
      );
      if (ok && mounted) {
        context.read<AppState>().setUnlocked(true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Scaffold(
      backgroundColor: AluColors.steelNavy,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.fingerprint, size: 76, color: Colors.white),
              const SizedBox(height: 16),
              Text(
                l10n.t('app_title'),
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.t('biometric_lock'),
                style: const TextStyle(color: Colors.white70, fontSize: 15),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.amberAccent)),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _busy ? null : _authenticate,
                style: FilledButton.styleFrom(backgroundColor: AluColors.safetyAmber),
                icon: const Icon(Icons.lock_open),
                label: Text(l10n.t('biometric_unlock')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
