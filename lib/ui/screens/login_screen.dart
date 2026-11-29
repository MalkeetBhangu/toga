import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/sign_in_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.onChooseLearner,
    this.onViewDownloads,
    this.onSignIn,
    this.onClearError,
    this.error,
    this.busy = false,
  });

  final VoidCallback? onChooseLearner;
  final VoidCallback? onViewDownloads;
  final Future<bool> Function(String email, String password)? onSignIn;
  final VoidCallback? onClearError;
  final String? error;
  final bool busy;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _passwordVisible = false;
  bool _showSignInUnavailable = false;

  Future<void> _submit() async {
    if (widget.busy || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    final signIn = widget.onSignIn;
    if (signIn == null) {
      setState(() => _showSignInUnavailable = true);
      return;
    }
    TextInput.finishAutofillContext(shouldSave: false);
    await signIn(_email.text, _password.text);
  }

  void _chooseLearner() {
    final chooseLearner = widget.onChooseLearner;
    if (chooseLearner == null) {
      _showDemoNotice(
        'Choose a demo learner',
        'Demo learners will appear here once mock accounts are configured.',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    TextInput.finishAutofillContext(shouldSave: false);
    chooseLearner();
  }

  void _clearStatus(String _) {
    widget.onClearError?.call();
    if (_showSignInUnavailable) {
      setState(() => _showSignInUnavailable = false);
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address.';
    return null;
  }

  Future<void> _showDemoNotice(String title, String message) async {
    FocusScope.of(context).unfocus();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SignInLayout(content: _buildForm(context));
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final error = _showSignInUnavailable
        ? 'Sign-in is unavailable in this build.'
        : widget.error;
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SignInHeader(
              title: 'Welcome back',
              subtitle: 'Sign in to your learner account',
            ),
            const SizedBox(height: 32),
            _LabeledField(
              label: 'Email address',
              labelStyle: labelStyle,
              field: TextFormField(
                controller: _email,
                enabled: !widget.busy,
                decoration: const InputDecoration(
                  hintText: 'Enter your email address',
                  errorMaxLines: 2,
                ),
                style: theme.textTheme.bodyMedium,
                autofillHints: const [AutofillHints.username],
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: _validateEmail,
                onChanged: _clearStatus,
              ),
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Password',
              labelStyle: labelStyle,
              field: TextFormField(
                controller: _password,
                enabled: !widget.busy,
                decoration: InputDecoration(
                  hintText: 'Enter your password',
                  errorMaxLines: 2,
                  suffixIcon: IconButton(
                    color: colors.onSurfaceVariant,
                    iconSize: 22,
                    tooltip: _passwordVisible
                        ? 'Hide password'
                        : 'Show password',
                    icon: Icon(
                      _passwordVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () => setState(() {
                      _passwordVisible = !_passwordVisible;
                    }),
                  ),
                ),
                style: theme.textTheme.bodyMedium,
                autofillHints: const [AutofillHints.password],
                obscureText: !_passwordVisible,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                onFieldSubmitted: (_) => _submit(),
                onChanged: _clearStatus,
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your password.'
                    : null,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colors.secondary,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 48),
                  textStyle: labelStyle,
                ),
                onPressed: () => _showDemoNotice(
                  'Forgot password?',
                  'Password recovery is unavailable in this demo build.',
                ),
                child: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: widget.busy ? null : _submit,
              child: Text(widget.busy ? 'Signing in…' : 'Sign in'),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.error,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: widget.busy ? null : _chooseLearner,
              child: const Text('Choose a demo learner'),
            ),
            if (widget.onViewDownloads case final viewDownloads?)
              TextButton(
                onPressed: widget.busy ? null : viewDownloads,
                child: const Text('View downloaded lessons'),
              ),
          ],
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.labelStyle,
    required this.field,
  });

  final String label;
  final TextStyle? labelStyle;
  final TextFormField field;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: labelStyle)),
        const SizedBox(height: 6),
        Semantics(label: label, child: field),
      ],
    );
  }
}
