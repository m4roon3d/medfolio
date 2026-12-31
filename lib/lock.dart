// App lock for the Android app: fingerprint, face or the phone's own PIN/pattern before records show.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import 'brand.dart';
import 'main.dart';
import 'theme.dart';

/// App lock only exists in the Android app; the web app relies on the browser profile.
bool get lockSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

final _auth = LocalAuthentication();
bool _authing = false;

/// Asks the phone to confirm it's the owner. Returns true on success.
Future<bool> confirmOwner(String reason) async {
  if (_authing) return false;
  _authing = true;
  try {
    return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
  } catch (_) {
    return false;
  } finally {
    _authing = false;
  }
}

Future<bool> lockAvailable() async {
  if (!lockSupported) return false;
  try {
    return await _auth.isDeviceSupported();
  } catch (_) {
    return false;
  }
}

/// Covers the app until the owner unlocks it, and again after it has been in the background a while.
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  static const _relockAfter = Duration(seconds: 60);
  bool locked = true;
  DateTime? _away;

  bool get _on => lockSupported && store.lockOn;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_onStore);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (store.loaded && !_on) locked = false; // turning the lock on mid-session doesn't lock straight away
    if (store.loaded && _on && locked && !_authing) _unlock();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (!_on || _authing) return; // the system's own unlock screen pauses the app too
    if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      _away ??= DateTime.now();
    } else if (s == AppLifecycleState.resumed) {
      final away = _away;
      _away = null;
      if (away != null && DateTime.now().difference(away) >= _relockAfter) {
        setState(() => locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    final ok = await confirmOwner('Unlock medfolio to see your medical records');
    if (ok && mounted) setState(() => locked = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!store.loaded || !_on || !locked) return widget.child;
    final b = context.bw;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const MedfolioLogo(size: 72),
              const SizedBox(height: 16),
              Text('medfolio is locked', style: context.tt.headlineSmall),
              const SizedBox(height: 8),
              Text('Use your fingerprint, face or phone PIN to open your records.',
                  textAlign: TextAlign.center, style: TextStyle(color: b.mute)),
              const SizedBox(height: 24),
              FilledButton.icon(onPressed: _unlock, icon: const Icon(Icons.fingerprint), label: const Text('Unlock')),
            ]),
          ),
        ),
      ),
    );
  }
}
