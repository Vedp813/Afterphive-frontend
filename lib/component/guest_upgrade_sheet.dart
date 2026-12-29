import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../provider/app_provider.dart';
import '../service/api_service.dart';
import '../theme/app_theme.dart';
import 'fun_widgets.dart';

/// Prompts a browsing Guest to sign in with Google or Email while keeping their hobbies & city in-place!
/// Uses `useSafeArea: true`, official 4-color `GoogleLogoMark`, and password visibility toggle.
Future<bool> showGuestUpgradeSheet(
  BuildContext context, {
  String actionLabel = 'match and chat',
}) async {
  final palette = AppPalette.of(context);
  final upgraded = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: palette.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _GuestUpgradeSheet(actionLabel: actionLabel),
  );
  return upgraded == true;
}

class _GuestUpgradeSheet extends StatefulWidget {
  final String actionLabel;

  const _GuestUpgradeSheet({required this.actionLabel});

  @override
  State<_GuestUpgradeSheet> createState() => _GuestUpgradeSheetState();
}

class _GuestUpgradeSheetState extends State<_GuestUpgradeSheet> {
  bool _showEmailForm = false;
  int _modeIdx = 0; // 0 = Create Account, 1 = Sign In
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  late final TextEditingController _nameCtrl;
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final me = context.read<AppProvider>().currentUser;
    final currentName = (me?.name ?? '').startsWith('Player ')
        ? ''
        : (me?.name ?? '');
    _nameCtrl = TextEditingController(text: currentName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleGoogle() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final provider = context.read<AppProvider>();
    final city = provider.currentUser?.city ?? 'Bengaluru';
    try {
      final ok = await provider.signInWithGoogle(city: city);
      if (ok && mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Google Sign-In could not complete. Try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleEmail() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;

    if (_modeIdx == 0 && name.isEmpty) {
      setState(() => _error = 'Please enter your name.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = 'Password should be at least 6 characters.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    final provider = context.read<AppProvider>();
    final me = provider.currentUser;
    try {
      if (_modeIdx == 0) {
        await provider.register(
          email: email,
          password: pass,
          name: name,
          city: me?.city ?? 'Bengaluru',
        );
      } else {
        await provider.login(email: email, password: pass);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not complete sign-in. Check your connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          bottomInset + bottomSafe + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: palette.brandSoft,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.verified_user_outlined,
                color: AppColors.brand,
                size: 25,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Sign in to ${widget.actionLabel}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your selected hobbies and city stay saved automatically — real accounts keep evening meetups trusted and safe.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: palette.textSecondary,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: palette.card,
                  side: BorderSide(color: palette.border),
                  minimumSize: const Size(double.infinity, 50),
                ),
                onPressed: _submitting ? null : _handleGoogle,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GoogleLogoMark(size: 19),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Continue with Google',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (!_showEmailForm)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => setState(() => _showEmailForm = true),
                  icon: const Icon(Icons.mail_outline_rounded, size: 19),
                  label: const Text('Continue with Email'),
                ),
              )
            else ...[
              const SizedBox(height: 6),
              SegmentedControlBar(
                labels: const ['Create Account', 'Sign In'],
                selectedIndex: _modeIdx,
                onChanged: (i) {
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _modeIdx = i;
                    _error = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              if (_modeIdx == 0) ...[
                TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  scrollPadding: const EdgeInsets.only(bottom: 140),
                  decoration: const InputDecoration(
                    hintText: 'Your name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                scrollPadding: const EdgeInsets.only(bottom: 140),
                decoration: const InputDecoration(
                  hintText: 'Email address',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passCtrl,
                obscureText: _obscurePassword,
                scrollPadding: const EdgeInsets.only(bottom: 140),
                onSubmitted: (_) => _handleEmail(),
                decoration: InputDecoration(
                  hintText: 'Password (6+ characters)',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _handleEmail,
                  child: Text(
                    _submitting
                        ? 'Saving...'
                        : (_modeIdx == 0
                            ? 'Save Account & Continue'
                            : 'Sign In & Continue'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
