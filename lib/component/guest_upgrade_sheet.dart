import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../provider/app_provider.dart';
import '../service/api_service.dart';
import '../theme/app_theme.dart';
import 'fun_widgets.dart';

/// Prompts a browsing Guest to sign in with Google or Email while keeping their hobbies & city in-place!
Future<bool> showGuestUpgradeSheet(
  BuildContext context, {
  String actionLabel = 'match and chat',
}) async {
  final upgraded = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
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
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleEmail() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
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
        final displayName = _nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text.trim()
            : email.split('@').first;
        await provider.register(
          email: email,
          password: pass,
          name: displayName,
          city: me?.city ?? 'Bengaluru',
        );
      } else {
        await provider.login(email: email, password: pass);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: AppColors.brandSoft,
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
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Your selected hobbies and city stay saved automatically — real accounts keep evening meetups trusted and safe.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.10),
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
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : _handleGoogle,
                icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                label: const Text('Continue with Google'),
              ),
            ),
            const SizedBox(height: 10),
            if (!_showEmailForm)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _showEmailForm = true),
                  icon: const Icon(Icons.mail_outline_rounded, size: 18),
                  label: const Text('Continue with Email'),
                ),
              )
            else ...[
              const SizedBox(height: 6),
              SegmentedControlBar(
                labels: const ['Create Account', 'Sign In'],
                selectedIndex: _modeIdx,
                onChanged: (i) => setState(() => _modeIdx = i),
              ),
              const SizedBox(height: 12),
              if (_modeIdx == 0) ...[
                TextField(
                  controller: _nameCtrl,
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
                decoration: const InputDecoration(
                  hintText: 'Email address',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'Password (6+ characters)',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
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
