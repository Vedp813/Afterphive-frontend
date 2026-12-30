import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../component/city_picker_sheet.dart';
import '../component/fun_widgets.dart';
import '../provider/app_provider.dart';
import '../service/api_service.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  int _modeIndex = 0; // 0 = Create Account, 1 = Sign In
  final _scrollCtrl = ScrollController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String _selectedCity = 'Bengaluru';
  bool _obscure = true;
  String? _inlineError;

  bool get _isLogin => _modeIndex == 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppProvider>().api.warmUpServer();
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _setError(String? msg) {
    if (!mounted) return;
    setState(() => _inlineError = msg);
  }

  Future<void> _pickCity() async {
    FocusScope.of(context).unfocus();
    final picked = await showCityPickerSheet(
      context,
      currentCity: _selectedCity,
    );
    if (picked != null && picked.trim().isNotEmpty && mounted) {
      setState(() => _selectedCity = picked.trim());
    }
  }

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _submitEmail() async {
    final provider = context.read<AppProvider>();
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    // Validate top-to-bottom inline (Name -> City -> Email -> Password) — never cover Password input with SnackBar!
    if (!_isLogin && name.isEmpty) {
      _setError('Please enter your name.');
      return;
    }
    if (!_emailRegex.hasMatch(email)) {
      _setError('Please enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      _setError('Password must be at least 6 characters.');
      return;
    }

    _setError(null);
    FocusScope.of(context).unfocus();

    try {
      if (_isLogin) {
        await provider.login(email: email, password: password);
      } else {
        await provider.register(
          email: email,
          password: password,
          name: name,
          city: _selectedCity,
        );
      }
    } on ApiException catch (e) {
      _setError(e.message);
    } catch (_) {
      _setError('Connection interrupted. Please check your internet and retry.');
    }
  }

  Future<void> _submitGoogle() async {
    _setError(null);
    FocusScope.of(context).unfocus();
    final provider = context.read<AppProvider>();
    try {
      await provider.signInWithGoogle(city: _selectedCity);
    } on ApiException catch (e) {
      _setError(e.message);
    } catch (_) {
      _setError('Google Sign-In could not complete. Please try again.');
    }
  }

  Future<void> _tryAsGuest() async {
    _setError(null);
    FocusScope.of(context).unfocus();
    final provider = context.read<AppProvider>();
    try {
      await provider.loginAsGuest(
        name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : null,
        city: _selectedCity,
      );
    } on ApiException catch (e) {
      _setError(e.message);
    } catch (_) {
      _setError('You appear to be offline. Connect once to start exploring.');
    }
  }

  Future<void> _openForgotPasswordSheet() async {
    FocusScope.of(context).unfocus();
    final palette = AppPalette.of(context);
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ForgotPasswordSheet(initialEmail: _emailCtrl.text.trim()),
    );
  }

  Widget _buildBrandBar(AppPalette palette) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 10),
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(
          bottom: BorderSide(color: palette.hairline, width: 0.8),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.sports_tennis_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text.rich(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  TextSpan(
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: palette.textPrimary,
                    ),
                    children: const [
                      TextSpan(text: 'AfterPhive'),
                      TextSpan(
                        text: '.',
                        style: TextStyle(color: AppColors.brand),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AppProvider>().busy;
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final compactVertical = screenHeight < 460 || bottomInset > 0;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Pinned Brand Header below SafeArea on portrait viewports; scrolls inline on compact landscape/IME!
            if (!compactVertical) _buildBrandBar(palette),

            // Top-anchored scroll view with visible Scrollbar indicator for 1.55x accessibility font scales
            Expanded(
              child: Scrollbar(
                controller: _scrollCtrl,
                thumbVisibility:
                    MediaQuery.textScalerOf(context).scale(1.0) > 1.25,
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    children: [
                      if (compactVertical) _buildBrandBar(palette),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          16,
                          24,
                          bottomInset > 0 ? 36 : 28,
                        ),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                        Text(
                          'Meet people who do what you love after 5.',
                          style: TextStyle(
                            fontSize: 27,
                            height: 1.18,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                            letterSpacing: -0.8,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Hyper-local badminton, evening walks, pickleball, turf football & hobby squads — 100% free.',
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.45,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 1-Tap Firebase Google Sign-In Button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: palette.card,
                              foregroundColor: palette.textPrimary,
                              side: BorderSide(color: palette.border),
                              minimumSize: const Size(double.infinity, 50),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: busy ? null : _submitGoogle,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const GoogleLogoMark(size: 19),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    'Continue with Google',
                                    textAlign: TextAlign.center,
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

                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            Flexible(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'or continue with email',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: palette.textTertiary,
                                  ),
                                ),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Email & Password Card
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: palette.card,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: palette.hairline),
                            boxShadow: palette.cardShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SegmentedControlBar(
                                labels: const ['Create Account', 'Sign In'],
                                selectedIndex: _modeIndex,
                                onChanged: (idx) {
                                  FocusScope.of(context).unfocus();
                                  setState(() {
                                    _modeIndex = idx;
                                    _inlineError = null;
                                  });
                                },
                              ),
                              if (_inlineError != null) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.dangerSoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.danger
                                          .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline_rounded,
                                        color: palette.dangerOnSurface,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _inlineError!,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: palette.dangerOnSurface,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),

                              if (!_isLogin) ...[
                                TextField(
                                  controller: _nameCtrl,
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.words,
                                  scrollPadding:
                                      const EdgeInsets.only(bottom: 150),
                                  onChanged: (_) {
                                    if (_inlineError != null) _setError(null);
                                  },
                                  decoration: const InputDecoration(
                                    hintText: 'Full name',
                                    prefixIcon:
                                        Icon(Icons.person_outline_rounded),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                // Normalized CityPicker selector (zero free-text 'blr'/'Banglore' fragmentation!)
                                Semantics(
                                  button: true,
                                  excludeSemantics: true,
                                  label:
                                      'Match city $_selectedCity. Tap to change city',
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: busy ? null : _pickCity,
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(minHeight: 52),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 13,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.subtle,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.location_on_outlined,
                                              color: palette.textSecondary,
                                              size: 22,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                _selectedCity,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: palette.textPrimary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Change',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: palette.brandOnSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],

                              TextField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                scrollPadding:
                                    const EdgeInsets.only(bottom: 160),
                                onChanged: (_) {
                                  if (_inlineError != null) _setError(null);
                                },
                                decoration: const InputDecoration(
                                  hintText: 'Email address',
                                  prefixIcon: Icon(Icons.mail_outline_rounded),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _passwordCtrl,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                // Extra scrollPadding ensures BOTH Password AND the CTA button stay visible above IME!
                                scrollPadding:
                                    const EdgeInsets.only(bottom: 160),
                                onChanged: (_) {
                                  if (_inlineError != null) _setError(null);
                                },
                                onSubmitted: (_) => _submitEmail(),
                                decoration: InputDecoration(
                                  hintText: 'Password (6+ characters)',
                                  prefixIcon:
                                      const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure
                                        ? 'Show password'
                                        : 'Hide password',
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                    icon: Icon(
                                      _obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),

                              if (_isLogin)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(64, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed:
                                        busy ? null : _openForgotPasswordSheet,
                                    child: Text(
                                      'Forgot password?',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: palette.brandOnSurface,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                const SizedBox(height: 16),

                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: busy ? null : _submitEmail,
                                  child: busy
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          _isLogin ? 'Sign In' : 'Get Started',
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        Center(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(160, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                            onPressed: busy ? null : _tryAsGuest,
                            icon: Icon(
                              Icons.explore_outlined,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                            label: Text(
                              'Continue as Guest',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForgotPasswordSheet extends StatefulWidget {
  final String initialEmail;
  const _ForgotPasswordSheet({required this.initialEmail});

  @override
  State<_ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<_ForgotPasswordSheet> {
  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _codeSent = false;
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendResetCode() async {
    final email = _emailCtrl.text.trim();
    if (!_AuthScreenState._emailRegex.hasMatch(email)) {
      setState(() => _error = 'Enter your valid account email address.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res =
          await context.read<AppProvider>().api.requestPasswordReset(email);
      final devCode = res['dev_reset_code']?.toString();
      if (mounted) {
        setState(() {
          _codeSent = true;
          _info = devCode != null && devCode.isNotEmpty
              ? 'Reset code generated (Dev preview: $devCode).'
              : 'Enter the 6-digit reset code for $email.';
          if (devCode != null && devCode.isNotEmpty) {
            _codeCtrl.text = devCode;
          }
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmReset() async {
    final email = _emailCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    final newPass = _newPassCtrl.text;
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit reset code.');
      return;
    }
    if (newPass.length < 6) {
      setState(() => _error = 'New password must be at least 6 characters.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AppProvider>().completePasswordReset(
            email: email,
            code: code,
            newPassword: newPass,
          );
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 14, 22, bottomInset + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Reset Password',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _codeSent
                  ? (_info ?? 'Enter your 6-digit code and choose a new password.')
                  : 'Enter your email to generate a 6-digit password reset code.',
              style: TextStyle(fontSize: 13.5, color: palette.textSecondary),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.dangerOnSurface,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _emailCtrl,
              enabled: !_codeSent,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'Email address',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
            if (_codeSent) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _codeCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  hintText: '6-digit code',
                  counterText: '',
                  prefixIcon: Icon(Icons.pin_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newPassCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  hintText: 'New password (6+ characters)',
                  prefixIcon: const Icon(Icons.lock_reset_rounded),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => setState(() {
                              _codeSent = false;
                              _error = null;
                              _info = null;
                            }),
                    child: const Text('Change email'),
                  ),
                  TextButton(
                    onPressed: _loading ? null : _sendResetCode,
                    child: const Text('Resend code'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading
                    ? null
                    : (_codeSent ? _confirmReset : _sendResetCode),
                child: Text(
                  _loading
                      ? 'Please wait...'
                      : (_codeSent
                          ? 'Update Password & Sign In'
                          : 'Send Reset Code'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
