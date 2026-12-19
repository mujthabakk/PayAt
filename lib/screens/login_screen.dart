import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  final Repository repo;
  const LoginScreen({super.key, required this.repo});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _signUp = false;
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_signUp) {
        await widget.repo.signUp(_email.text, _password.text);
      } else {
        await widget.repo.signIn(_email.text, _password.text);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _switchMode() => setState(() {
    _signUp = !_signUp;
    _error = null;
    _confirm.clear();
    _form.currentState?.reset();
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: wide ? AppColors.surface : AppColors.paper,
      body: Row(
        children: [
          if (wide) const Expanded(flex: 5, child: _LedgerPanel()),
          Expanded(
            flex: 4,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: _buildForm(wide),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm(bool wide) {
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!wide) ...[
              const Align(
                alignment: Alignment.centerLeft,
                child: Wordmark(size: 26),
              ),
              const SizedBox(height: 40),
            ],
            Text(
              _signUp ? 'Create account' : 'Sign in',
              style: AppType.serif(size: 40),
            ),
            const SizedBox(height: 8),
            Text(
              _signUp
                  ? 'You will see and manage only the entries you record.'
                  : 'Welcome to your cash book. Enter your email and password.',
              style: AppType.sans(color: AppColors.ink2, height: 1.45),
            ),
            if (widget.repo.isDemo) ...[
              const SizedBox(height: 20),
              const InlineNotice(
                'Demo mode. Firebase is not connected, so entries are kept '
                'on this device only. See SETUP.md to connect it.',
              ),
            ],
            const SizedBox(height: 32),
            const FieldLabel('Email'),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              style: AppType.sans(),
              decoration: const InputDecoration(hintText: 'name@company.com'),
              validator: (v) {
                final s = v?.trim() ?? '';
                if (s.isEmpty) return 'Enter your email';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
                  return 'That email address looks incomplete';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            const FieldLabel('Password'),
            TextFormField(
              controller: _password,
              obscureText: _hide,
              autofillHints: [
                _signUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              textInputAction: _signUp
                  ? TextInputAction.next
                  : TextInputAction.done,
              onFieldSubmitted: (_) => _signUp ? null : _submit(),
              style: AppType.sans(),
              decoration: InputDecoration(
                suffixIcon: TextButton(
                  onPressed: () => setState(() => _hide = !_hide),
                  child: Text(
                    _hide ? 'Show' : 'Hide',
                    style: AppType.sans(
                      size: 13,
                      weight: FontWeight.w600,
                      color: AppColors.ink2,
                    ),
                  ),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Enter a password';
                if (_signUp && v.length < 6) {
                  return 'Use at least 6 characters';
                }
                return null;
              },
            ),
            if (_signUp) ...[
              const SizedBox(height: 18),
              const FieldLabel('Confirm password'),
              TextFormField(
                controller: _confirm,
                obscureText: _hide,
                autofillHints: const [AutofillHints.newPassword],
                onFieldSubmitted: (_) => _submit(),
                style: AppType.sans(),
                validator: (v) => v != _password.text
                    ? 'The two passwords do not match'
                    : null,
              ),
            ],
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: InlineNotice(_error!, error: true),
                    ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              child: _busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(_signUp ? 'Create account' : 'Sign in'),
            ),
            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  _signUp ? 'Already have an account?' : 'New here?',
                  style: AppType.sans(size: 13, color: AppColors.ink2),
                ),
                TextButton(
                  onPressed: _busy ? null : _switchMode,
                  child: Text(
                    _signUp ? 'Sign in' : 'Create an account',
                    style: AppType.sans(
                      size: 13,
                      weight: FontWeight.w600,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Left side on wide screens: dark ink page with a ruled ledger sketch.
class _LedgerPanel extends StatelessWidget {
  const _LedgerPanel();

  @override
  Widget build(BuildContext context) {
    const paperOnInk = Color(0xFFEDE9E0);
    final faint = paperOnInk.withValues(alpha: 0.55);
    return Container(
      color: AppColors.ink,
      padding: const EdgeInsets.fromLTRB(56, 48, 56, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Wordmark(size: 26, color: paperOnInk),
          const Spacer(flex: 2),
          Text(
            'Every rupee\nwritten down.',
            style: AppType.serif(size: 64, color: paperOnInk, height: 1.0),
          ),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              'A simple cash book for collections. Record who paid, how they '
              'paid and how much, then hand over a clean report.',
              style: AppType.sans(size: 15, color: faint, height: 1.55),
            ),
          ),
          const SizedBox(height: 44),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: const _LedgerSketch(color: paperOnInk),
          ),
          const Spacer(flex: 3),
          Text(
            '${AppConfig.appName} · ${DateTime.now().year}',
            style: AppType.sans(size: 12, color: faint),
          ),
        ],
      ),
    );
  }
}

/// A few ruled ledger lines with blank amounts: decoration, not data.
class _LedgerSketch extends StatelessWidget {
  final Color color;
  const _LedgerSketch({required this.color});

  @override
  Widget build(BuildContext context) {
    final rule = color.withValues(alpha: 0.16);
    final ink = color.withValues(alpha: 0.28);
    Widget bar(double w) => Container(
      width: w,
      height: 6,
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(3),
      ),
    );
    Widget row(int sn, double name, double amount) => Container(
      height: 38,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: rule)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(
              '$sn'.padLeft(2, '0'),
              style: AppType.figures(
                size: 12,
                color: color.withValues(alpha: 0.45),
              ),
            ),
          ),
          bar(name),
          const Spacer(),
          bar(amount),
        ],
      ),
    );
    return Column(
      children: [
        Container(
          height: 28,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: ink)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 36,
                child: Text(
                  'NO.',
                  style: AppType.eyebrow(color: color.withValues(alpha: 0.45)),
                ),
              ),
              Text(
                'RECEIVED FROM',
                style: AppType.eyebrow(color: color.withValues(alpha: 0.45)),
              ),
              const Spacer(),
              Text(
                'AMOUNT',
                style: AppType.eyebrow(color: color.withValues(alpha: 0.45)),
              ),
            ],
          ),
        ),
        row(1, 132, 54),
        row(2, 96, 40),
        row(3, 150, 62),
        row(4, 110, 48),
        const SizedBox(height: 10),
        Row(
          children: [
            const Spacer(),
            SizedBox(
              width: 90,
              child: Column(
                children: [
                  Container(height: 1, color: color.withValues(alpha: 0.6)),
                  const SizedBox(height: 2),
                  Container(height: 1, color: color.withValues(alpha: 0.6)),
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: bar(70)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
