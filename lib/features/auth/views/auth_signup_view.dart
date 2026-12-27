import 'package:flutter/material.dart';
import 'package:ferti_360/features/appointments/views/main_scaffold.dart';
import 'package:ferti_360/features/onboarding/views/onboarding_view.dart';
import 'auth_sign_up_viewmodel.dart';

class AuthSignupView extends StatefulWidget {
  final String role;

  const AuthSignupView({super.key, required this.role});

  @override
  State<AuthSignupView> createState() => _AuthSignupViewState();
}

class _AuthSignupViewState extends State<AuthSignupView> {
  static const Color _green = Color(0xFF2E8B62);
  static const Color _teal = Color(0xFF3DA992);
  static const Color _ink = Color(0xFF1F2D2A);
  static const Color _muted = Color(0xFF7D8785);
  static const Color _line = Color(0xFFC9D5D2);

  final _viewModel = AuthSignupViewModel();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _codeController = TextEditingController();
  bool _agreed = true;
  bool _hidePassword = true;

  @override
  void initState() {
    super.initState();
    _handle(_viewModel.restoreSession());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _codeController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _switchTo(AuthMode mode) {
    _passwordController.clear();
    _confirmController.clear();
    _codeController.clear();
    _viewModel.switchTo(mode);
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final mode = _viewModel.mode;
    final password = _passwordController.text;

    final valid = _viewModel.errors.validate({
      if (mode == AuthMode.verify)
        'code': _codeController.text.trim().isEmpty ? 'Enter the code' : null
      else ...{
        'email': _viewModel.validateEmail(_emailController.text),
        'password': _viewModel.validatePassword(password),
      },
      if (mode == AuthMode.signUp) ...{
        'name':
        _nameController.text.trim().isEmpty ? 'Enter your name' : null,
        'confirm': _confirmController.text != password
            ? 'Passwords do not match'
            : null,
        'terms': _agreed ? null : 'Please accept the terms to continue',
      },
    });
    if (!valid) return;

    // Only one password goes to the backend; confirm is checked here.
    _handle(_viewModel.submit(
      name: _nameController.text,
      email: _emailController.text,
      password: password,
      code: _codeController.text,
      role: widget.role,
    ));
  }

  Future<void> _handle(Future<AuthDestination> action) async {
    final destination = await action;
    if (!mounted || destination == AuthDestination.stay) return;

    final args = _viewModel.dashboard;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => destination == AuthDestination.onboarding
            ? const OnboardingView()
            : MainScaffold(
          age: args!.age,
          firstDayOfPeriod: args.firstDayOfPeriod,
          cycleLength: args.cycleLength,
          selectedSymptoms: args.selectedSymptoms,
          categorizedSymptoms: args.categorizedSymptoms,
          otherIssues: args.otherIssues,
        ),
      ),
          (route) => false,
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color),
  );

  Widget _field(
      String id,
      TextEditingController controller,
      String label,
      String hint, {
        bool secret = false,
        TextInputType? keyboard,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
              const TextStyle(fontWeight: FontWeight.w600, color: _ink)),
          const SizedBox(height: 8),
          TextField(
            key: ValueKey(id),
            controller: controller,
            obscureText: secret && _hidePassword,
            keyboardType: keyboard,
            autocorrect: false,
            enableSuggestions: !secret,
            onTap: () => _viewModel.errors.clear(id),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: _muted),
              errorText: _viewModel.errors.fieldError(id),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              suffixIcon: secret
                  ? IconButton(
                tooltip:
                _hidePassword ? 'Show password' : 'Hide password',
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: _muted,
                ),
                onPressed: () =>
                    setState(() => _hidePassword = !_hidePassword),
              )
                  : null,
              enabledBorder: _border(_line),
              focusedBorder: _border(_green),
              errorBorder: _border(Colors.red),
              focusedErrorBorder: _border(Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Widget _terms() {
    const link = TextStyle(color: _green, fontWeight: FontWeight.w600);
    final error = _viewModel.errors.fieldError('terms');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Checkbox(
              value: _agreed,
              activeColor: _green,
              onChanged: (value) {
                _viewModel.errors.clear('terms');
                setState(() => _agreed = value ?? false);
              },
            ),
            const Expanded(
              child: Text.rich(
                TextSpan(
                  text: 'By continuing, you agree to our ',
                  style: TextStyle(color: _muted, fontSize: 12.5),
                  children: [
                    TextSpan(text: 'Terms of Service', style: link),
                    TextSpan(text: ' & '),
                    TextSpan(text: 'Privacy Policy.', style: link),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (error != null)
          Text(error, style: const TextStyle(color: Colors.red, fontSize: 12)),
      ],
    );
  }

  Widget _primaryButton(String label) {
    final busy = _viewModel.isLoading;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_green, _teal]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: FilledButton(
        onPressed: busy ? null : _submit,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          minimumSize: const Size.fromHeight(54),
        ),
        child: busy
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: Colors.white),
        )
            : Text(label,
            style: const TextStyle(fontSize: 17, color: Colors.white)),
      ),
    );
  }

  Widget _googleSection(String label) {
    const divider = Expanded(child: Divider(color: _line));
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Row(children: [
            divider,
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('or', style: TextStyle(color: _muted)),
            ),
            divider,
          ]),
        ),
        OutlinedButton.icon(
          onPressed: _viewModel.isLoading
              ? null
              : () =>
              _handle(_viewModel.signInWithGoogle(role: widget.role)),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _ink,
            side: const BorderSide(color: _line),
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          icon: Image.asset(
            'assets/google.png',
            width: 24,
            height: 24,
            errorBuilder: (_, __, ___) => const Text('G',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
          label: Text(label),
        ),
      ],
    );
  }

  Widget _footer(String question, String action, VoidCallback onTap) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(question, style: const TextStyle(color: _ink)),
        TextButton(
          onPressed: _viewModel.isLoading ? null : onTap,
          child: Text(action,
              style: const TextStyle(
                  color: _green, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  Widget _content() {
    final mode = _viewModel.mode;
    final error = _viewModel.errors.general;
    final (title, subtitle, button) = switch (mode) {
      AuthMode.signIn => (
      'Welcome Back',
      'Sign in to your account',
      'Sign In'
      ),
      AuthMode.signUp => (
      'Create Account',
      'Sign up to explore tools',
      'Sign Up'
      ),
      AuthMode.verify => (
      'Verify Email',
      'Enter the code sent to ${_emailController.text.trim()}',
      'Verify'
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Image.asset(
          'assets/logo.png',
          height: 100,
          errorBuilder: (_, __, ___) => const SizedBox(height: 100),
        ),
        const SizedBox(height: 24),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 30, fontWeight: FontWeight.w700, color: _ink)),
        const SizedBox(height: 4),
        Text(subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted)),
        const SizedBox(height: 28),
        if (mode == AuthMode.verify)
          _field('code', _codeController, 'Verification code', '123456',
              keyboard: TextInputType.number)
        else ...[
          if (mode == AuthMode.signUp)
            _field('name', _nameController, 'Name', 'John Doe',
                keyboard: TextInputType.name),
          _field('email', _emailController, 'Email', 'john@example.com',
              keyboard: TextInputType.emailAddress),
          _field('password', _passwordController, 'Password',
              'Enter password',
              secret: true),
        ],
        if (mode == AuthMode.signUp) ...[
          _field('confirm', _confirmController, 'Confirm Password',
              'Re-enter password',
              secret: true),
          _terms(),
          const SizedBox(height: 12),
        ],
        if (error != null) ...[
          Text(error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 12),
        ],
        _primaryButton(button),
        if (mode != AuthMode.verify)
          _googleSection(mode == AuthMode.signIn
              ? 'Sign in with Google'
              : 'Sign up with Google'),
        const SizedBox(height: 16),
        if (mode == AuthMode.signIn)
          _footer('New to the platform?', 'Sign Up',
                  () => _switchTo(AuthMode.signUp)),
        if (mode == AuthMode.signUp)
          _footer(
              _viewModel.accountExists
                  ? 'This email is registered.'
                  : 'Already have an account?',
              'Sign In',
                  () => _switchTo(AuthMode.signIn)),
        if (mode == AuthMode.verify) ...[
          _footer(
              "Didn't get it?",
              'Send a new code',
                  () =>
                  _handle(_viewModel.resendCode(_emailController.text))),
          _footer('Wrong account?', 'Back to Sign In',
                  () => _switchTo(AuthMode.signIn)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFFE3F0EC), Colors.white, Color(0xFFE3F0EC)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
              child: ListenableBuilder(
                listenable:
                Listenable.merge([_viewModel, _viewModel.errors]),
                builder: (context, _) => _content(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
