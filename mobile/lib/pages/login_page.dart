import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../theme.dart';
import '../widgets/notice.dart';

const _brandBlue = Color(0xFF4F46E5);

String _formatCountdown(int totalSeconds) {
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.session});

  final Session session;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _server = TextEditingController(
    text: widget.session.server?.toString() ?? '',
  );
  final _username = TextEditingController();
  final _password = TextEditingController();

  String? _serverError;
  String? _usernameError;
  String? _passwordError;
  String? _failure;
  bool _obscure = true;
  bool _loading = false;
  // An end time, not a counter: iOS stops timers while the app is in the background.
  DateTime? _lockedUntil;
  Timer? _lockTimer;

  @override
  void dispose() {
    _lockTimer?.cancel();
    _server.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  int get _lockSeconds {
    final milliseconds =
        _lockedUntil?.difference(DateTime.now()).inMilliseconds ?? 0;
    return milliseconds <= 0 ? 0 : (milliseconds / 1000).ceil();
  }

  bool get _locked => _lockSeconds > 0;

  void _clearLock() {
    _lockTimer?.cancel();
    _lockTimer = null;
    _lockedUntil = null;
  }

  void _startLock(int seconds) {
    _lockTimer?.cancel();
    _lockedUntil = DateTime.now().add(Duration(seconds: seconds));
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (!_locked) _clearLock();
      });
    });
  }

  String _failureText(
    LoginFailure failure,
    String address,
  ) => switch (failure) {
    LoginFailure.wrongCredentials => 'Invalid username or password',
    LoginFailure.emailNotConfirmed => 'Confirm your email first, then log in.',
    LoginFailure.passwordExpired =>
      'Your password has expired. Change it in the web app, then log in.',
    LoginFailure.locked => '',
    LoginFailure.unreachable =>
      'Cannot reach $address. Check your Wi-Fi or VPN, and allow local network access in Settings > Privacy & Security > Local Network.',
    LoginFailure.notKeepItSimple =>
      'No KeepItSimple server at $address. Use the address of the web app.',
  };

  Future<void> _submit() async {
    final server = parseServerAddress(_server.text);
    final username = _username.text.trim();
    final password = _password.text;
    setState(() {
      _serverError = server == null
          ? 'Enter an address that starts with http:// or https://.'
          : null;
      _usernameError = username.isEmpty ? 'Username is required.' : null;
      _passwordError = password.isEmpty ? 'Password is required.' : null;
      _failure = null;
    });
    if (server == null || username.isEmpty || password.isEmpty) return;

    setState(() => _loading = true);
    try {
      await widget.session.login(server, username, password);
      // On success the App swaps this page out; nothing else to do here.
    } on LoginException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.failure == LoginFailure.locked) {
          _startLock(e.retryAfterSeconds);
        } else {
          _failure = _failureText(e.failure, server.toString());
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failure = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final serverUri = parseServerAddress(_server.text);
    final showHttpWarning = serverUri != null && serverUri.scheme == 'http';
    final disabled = _loading || _locked;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Image.asset('assets/logo.png', width: 32, height: 32),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'KeepItSimple',
                          style: appText(
                            20,
                            weight: FontWeight.w600,
                            color: c.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Welcome back',
                    textAlign: TextAlign.center,
                    style: appText(
                      36,
                      weight: FontWeight.w600,
                      color: c.foreground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Enter your credentials to access your account.',
                    textAlign: TextAlign.center,
                    style: appText(16, color: c.mutedForeground),
                  ),
                  const SizedBox(height: 32),
                  _Field(
                    label: 'Server address',
                    error: _serverError,
                    child: TextField(
                      controller: _server,
                      style: appText(16, color: c.foreground),
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      textCapitalization: TextCapitalization.none,
                      decoration: _fieldDecoration(hint: 'https://'),
                      onChanged: (_) => setState(() => _serverError = null),
                    ),
                  ),
                  if (showHttpWarning) ...[
                    const SizedBox(height: 8),
                    const Notice(
                      icon: LucideIcons.triangleAlert,
                      text: 'This address is not HTTPS. Your password and financial data travel unencrypted, so other people on the network could read them.',
                    ),
                  ],
                  const SizedBox(height: 16),
                  _Field(
                    label: 'Username',
                    error: _usernameError,
                    child: TextField(
                      controller: _username,
                      style: appText(16, color: c.foreground),
                      decoration: _fieldDecoration(),
                      autofillHints: const [AutofillHints.username],
                      autocorrect: false,
                      textCapitalization: TextCapitalization.none,
                      onChanged: (_) {
                        setState(() {
                          _usernameError = null;
                          _clearLock();
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Field(
                    label: 'Password',
                    error: _passwordError,
                    child: TextField(
                      controller: _password,
                      style: appText(16, color: c.foreground),
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() => _passwordError = null),
                      onSubmitted: (_) => _submit(),
                      decoration: _fieldDecoration(
                        suffix: IconButton(
                          tooltip: _obscure ? 'Show password' : 'Hide password',
                          constraints: const BoxConstraints.tightFor(
                            width: 40,
                            height: 40,
                          ),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                            size: 16,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_locked)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Notice(
                        icon: LucideIcons.lockKeyhole,
                        destructive: true,
                        text:
                            'Your account is locked after too many failed attempts. Try again in ${_formatCountdown(_lockSeconds)}.',
                      ),
                    ),
                  if (_failure != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Notice(
                        icon: LucideIcons.circleAlert,
                        text: _failure!,
                        destructive: true,
                      ),
                    ),
                  Opacity(
                    opacity: disabled ? 0.5 : 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: FilledButton(
                        onPressed: disabled ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: _brandBlue,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: _brandBlue,
                          disabledForegroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          'Log in',
                          style: appText(
                            14,
                            weight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

InputDecoration _fieldDecoration({String? hint, Widget? suffix}) =>
    InputDecoration(
      isDense: true,
      hintText: hint,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      suffixIcon: suffix,
    );

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.error});

  final String label;
  final String? error;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: appText(14, weight: FontWeight.w500, color: c.foreground),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: error != null ? c.destructive : c.input,
              ),
            ),
            child: child,
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(error!, style: appText(12, color: c.destructive)),
          ),
      ],
    );
  }
}
