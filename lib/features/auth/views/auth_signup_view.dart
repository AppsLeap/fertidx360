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
  static const Color _teal = Color(0xFF5DADA4);

  final AuthSignupViewModel _viewModel = AuthSignupViewModel();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _handle(_viewModel.restoreSession());
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    _handle(_viewModel.submit(
      email: _emailController.text,
      password: _passwordController.text,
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

  Widget _field(
      TextEditingController controller,
      String label,
      String? Function(String?) validator, {
        bool hidden = false,
        TextInputType? keyboard,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        key: ValueKey(label),
        controller: controller,
        obscureText: hidden,
        keyboardType: keyboard,
        autocorrect: false,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _link(String label, VoidCallback onTap) {
    return TextButton(
      onPressed: _viewModel.isLoading ? null : onTap,
      child: Text(label, style: const TextStyle(color: _teal)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) => _form(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final mode = _viewModel.mode;
    final busy = _viewModel.isLoading;
    final (title, button) = switch (mode) {
      AuthMode.signIn => ('Sign In', 'Sign In'),
      AuthMode.signUp => ('Create Account', 'Sign Up'),
      AuthMode.verify => ('Verify Email', 'Verify'),
    };

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset('assets/logo.png', width: 60, height: 60),
          const SizedBox(height: 24),
          Text(
            '$title\n(${widget.role})',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w500,
              color: _teal,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 28),
          if (mode == AuthMode.verify) ...[
            Text('Enter the code sent to ${_emailController.text.trim()}.'),
            const SizedBox(height: 16),
            _field(
              _codeController,
              'Verification code',
                  (v) => (v ?? '').trim().isEmpty ? 'Enter the code' : null,
              keyboard: TextInputType.number,
            ),
          ] else ...[
            _field(_emailController, 'Email', _viewModel.validateEmail,
                keyboard: TextInputType.emailAddress),
            _field(_passwordController, 'Password', _viewModel.validatePassword,
                hidden: true),
          ],
          if (_viewModel.errorMessage != null) ...[
            Text(_viewModel.errorMessage!,
                style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: busy ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: _teal,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: busy
                ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : Text(button),
          ),
          if (mode != AuthMode.verify) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => _handle(
                  _viewModel.signInWithGoogle(role: widget.role)),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF2D2D2D),
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: const Text('Continue with Google'),
            ),
          ],
          const SizedBox(height: 12),
          if (mode == AuthMode.signIn)
            _link('New user? Sign Up',
                    () => _viewModel.switchTo(AuthMode.signUp)),
          if (mode == AuthMode.signUp)
            _link(
              _viewModel.accountExists
                  ? 'Go to Sign In'
                  : 'Already have an account? Sign In',
                  () => _viewModel.switchTo(AuthMode.signIn),
            ),
          if (mode == AuthMode.verify) ...[
            _link(
              'Send a new code',
                  () => _handle(_viewModel.resendCode(_emailController.text)),
            ),
            _link('Back to Sign In',
                    () => _viewModel.switchTo(AuthMode.signIn)),
          ],
        ],
      ),
    );
  }
}
