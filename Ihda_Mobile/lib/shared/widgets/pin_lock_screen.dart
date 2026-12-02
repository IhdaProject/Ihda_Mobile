import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../app/theme/app_spacing.dart';
import '../../features/settings/presentation/providers/settings_providers.dart';
import 'app_toast.dart';

class PinLockScreen extends ConsumerStatefulWidget {
  final String serviceTitle;
  final VoidCallback onUnlocked;

  const PinLockScreen({
    super.key,
    required this.serviceTitle,
    required this.onUnlocked,
  });

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  String _enteredPin = '';
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settings = ref.read(settingsControllerProvider).valueOrNull;
      if (settings?.biometricsEnabled == true) {
        _tryBiometrics();
      }
    });
  }

  Future<void> _tryBiometrics() async {
    final settings = ref.read(settingsControllerProvider).valueOrNull;
    if (settings?.biometricsEnabled != true) {
      showAppToast(context, 'Biometrik autentifikatsiya sozlamalardan o\'chirilgan', icon: Icons.info_outline_rounded);
      return;
    }
    try {
      final canAuthenticateWithBiometrics = await _auth.canCheckBiometrics;
      final canAuthenticate = canAuthenticateWithBiometrics || await _auth.isDeviceSupported();
      if (!canAuthenticate) return;

      final didAuthenticate = await _auth.authenticate(
        localizedReason: '${widget.serviceTitle} bo\'limiga kirish uchun shaxsingizni tasdiqlang',
      );

      if (didAuthenticate && mounted) {
        widget.onUnlocked();
      }
    } catch (_) {}
  }

  void _onNumberPressed(String digit) {
    if (_enteredPin.length < 6) {
      setState(() {
        _enteredPin += digit;
      });
      HapticFeedback.lightImpact();

      if (_enteredPin.length == 6) {
        _verifyPin();
      }
    }
  }

  void _onDeletePressed() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      });
      HapticFeedback.selectionClick();
    }
  }

  void _verifyPin() {
    final settings = ref.read(settingsControllerProvider).valueOrNull;
    final correctPin = settings?.pinCode ?? '123456';

    if (_enteredPin == correctPin) {
      HapticFeedback.mediumImpact();
      widget.onUnlocked();
    } else {
      HapticFeedback.heavyImpact();
      showAppToast(context, 'Parol noto\'g\'ri! Qaytadan urinib ko\'ring.', icon: Icons.error_outline_rounded);
      setState(() {
        _enteredPin = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            children: [
              const Spacer(flex: 1),
              // Padlock Icon
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_rounded, size: 36, color: primaryColor),
              ),
              const SizedBox(height: 20),
              Text(
                widget.serviceTitle,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Himoyalangan bo\'lim. 6 xonali parolni kiriting.',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // PIN Dots (6 circles)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (index) {
                  final isFilled = index < _enteredPin.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isFilled
                          ? primaryColor
                          : (isDark ? Colors.white24 : Colors.black12),
                    ),
                  );
                }),
              ),
              const Spacer(flex: 1),

              // Keypad (3x4 grid)
              Container(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _KeypadButton(label: '1', onTap: () => _onNumberPressed('1')),
                        _KeypadButton(label: '2', onTap: () => _onNumberPressed('2')),
                        _KeypadButton(label: '3', onTap: () => _onNumberPressed('3')),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _KeypadButton(label: '4', onTap: () => _onNumberPressed('4')),
                        _KeypadButton(label: '5', onTap: () => _onNumberPressed('5')),
                        _KeypadButton(label: '6', onTap: () => _onNumberPressed('6')),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _KeypadButton(label: '7', onTap: () => _onNumberPressed('7')),
                        _KeypadButton(label: '8', onTap: () => _onNumberPressed('8')),
                        _KeypadButton(label: '9', onTap: () => _onNumberPressed('9')),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Biometric Button
                        IconButton(
                          icon: Icon(Icons.fingerprint_rounded, size: 30, color: primaryColor),
                          onPressed: _tryBiometrics,
                          tooltip: 'Biometrikadan foydalanish',
                        ),
                        _KeypadButton(label: '0', onTap: () => _onNumberPressed('0')),
                        // Delete Button
                        IconButton(
                          icon: Icon(Icons.backspace_outlined, size: 24, color: isDark ? Colors.white70 : Colors.black87),
                          onPressed: _onDeletePressed,
                          tooltip: 'O\'chirish',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeypadButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(36),
        child: Container(
          width: 68,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
