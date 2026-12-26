// ignore_for_file: file_names

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ohana/features/auth/data/auth_repository.dart';

const _forest = Color(0xFF173D30);
const _emerald = Color(0xFF285B45);
const _lime = Color(0xFFD6E8B5);
const _warmBackground = Color(0xFFF7F7F0);
const _ink = Color(0xFF252B28);
const _mutedInk = Color(0xFF555E59);
const _outline = Color(0xFFDCE2DC);

class LoginPage extends StatefulWidget {
  const LoginPage({required this.onSignIn, super.key});

  final Future<void> Function(String phone, String password) onSignIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hidePassword = true;
  bool _phoneFocused = false;
  bool _passwordFocused = false;
  bool _phoneErrorVisible = false;
  bool _passwordErrorVisible = false;
  bool _isSubmitting = false;
  String? _loginError;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final phoneIsEmpty = _phoneController.text.trim().isEmpty;
    final passwordIsEmpty = _passwordController.text.isEmpty;

    setState(() {
      _phoneErrorVisible = phoneIsEmpty;
      _passwordErrorVisible = passwordIsEmpty;
    });

    if (phoneIsEmpty || passwordIsEmpty) return;

    var phoneDigits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    if (phoneDigits.startsWith('251')) {
      phoneDigits = phoneDigits.substring(3);
    }
    if (phoneDigits.startsWith('0')) {
      phoneDigits = phoneDigits.substring(1);
    }

    setState(() {
      _isSubmitting = true;
      _loginError = null;
    });

    try {
      await widget.onSignIn('+251$phoneDigits', _passwordController.text);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (error) {
      if (mounted) setState(() => _loginError = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _loginError =
              'Sign-in could not be completed. Your offline sales are safe.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _warmBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pageWidth = math.min(constraints.maxWidth, 448.0);

            return SingleChildScrollView(
              child: Center(
                child: SizedBox(
                  width: pageWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 420, child: _HeroSection()),
                      Transform.translate(
                        offset: const Offset(0, -28),
                        child: _buildLoginPanel(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLoginPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      decoration: BoxDecoration(
        color: _warmBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: _forest.withValues(alpha: 0.18),
            offset: const Offset(0, -12),
            blurRadius: 28,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Sign in to Ohana',
                style: TextStyle(
                  color: _ink,
                  fontSize: 24,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Access your shop and pick up where you left off.',
                style: TextStyle(color: _mutedInk, fontSize: 15, height: 1.45),
              ),
              const SizedBox(height: 6),
              const Text(
                'Sign-in is optional for offline sales.',
                style: TextStyle(color: _mutedInk, fontSize: 13),
              ),
              const SizedBox(height: 24),
              _fieldLabel('Phone Number'),
              const SizedBox(height: 8),
              Focus(
                onFocusChange: (focused) {
                  setState(() {
                    _phoneFocused = focused;
                    if (focused) _phoneErrorVisible = false;
                  });
                },
                child: _inputShell(
                  focused: _phoneFocused,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.call_outlined,
                        size: 20,
                        color: _mutedInk,
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        '+251',
                        style: TextStyle(
                          color: _forest,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(width: 1, height: 26, color: _outline),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _phoneController,
                          onChanged: (_) {
                            if (_phoneErrorVisible) {
                              setState(() => _phoneErrorVisible = false);
                            }
                          },
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          style: const TextStyle(color: _ink, fontSize: 16),
                          decoration: InputDecoration(
                            hintText: '91 234 5678',
                            errorText: _phoneErrorVisible
                                ? 'Enter your phone number'
                                : null,
                            filled: false,
                            fillColor: Colors.transparent,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _fieldLabel('Password'),
              const SizedBox(height: 8),
              Focus(
                onFocusChange: (focused) {
                  setState(() {
                    _passwordFocused = focused;
                    if (focused) _passwordErrorVisible = false;
                  });
                },
                child: _inputShell(
                  focused: _passwordFocused,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        size: 20,
                        color: _mutedInk,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _passwordController,
                          onChanged: (_) {
                            if (_passwordErrorVisible) {
                              setState(() => _passwordErrorVisible = false);
                            }
                          },
                          obscureText: _hidePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onFieldSubmitted: (_) => _submit(),
                          style: const TextStyle(color: _ink, fontSize: 16),
                          decoration: InputDecoration(
                            hintText: 'Enter your password',
                            errorText: _passwordErrorVisible
                                ? 'Password is required'
                                : null,
                            filled: false,
                            fillColor: Colors.transparent,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _hidePassword
                            ? 'Show password'
                            : 'Hide password',
                        onPressed: () {
                          setState(() => _hidePassword = !_hidePassword);
                        },
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: _mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_loginError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _loginError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ],
              const SizedBox(height: 4),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _forest,
                    foregroundColor: Colors.white,
                    elevation: 3,
                    shadowColor: _forest.withValues(alpha: 0.28),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(width: 32),
                            const Text(
                              'Sign In',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: _lime.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.arrow_forward,
                                size: 18,
                                color: _lime,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: TextButton.styleFrom(foregroundColor: _emerald),
                child: const Text(
                  'Continue offline',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Column(
            children: [
              const Divider(color: _outline, height: 1),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.shopping_basket_outlined,
                    size: 16,
                    color: _emerald,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Your shop. Everything in harmony.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _mutedInk.withValues(alpha: 0.9),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: _ink,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _inputShell({required bool focused, required Widget child}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: focused ? _emerald : _outline,
          width: focused ? 1.5 : 1,
        ),
        boxShadow: focused
            ? [BoxShadow(color: _lime.withValues(alpha: 0.6), spreadRadius: 2)]
            : [
                BoxShadow(
                  color: _forest.withValues(alpha: 0.04),
                  offset: const Offset(0, 1),
                  blurRadius: 2,
                ),
              ],
      ),
      child: child,
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        const Positioned.fill(child: _HeroBackground()),
        Positioned(
          top: -40,
          right: -40,
          child: Container(
            width: 256,
            height: 256,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _lime.withValues(alpha: 0.2)),
            ),
          ),
        ),
        Positioned(
          top: -10,
          right: -10,
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _lime.withValues(alpha: 0.16)),
            ),
          ),
        ),
        Positioned(
          top: 50,
          right: 58,
          child: Transform.rotate(
            angle: 0.31,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
            ),
          ),
        ),
        Positioned(
          top: 56,
          right: 24,
          child: _dot(8, _lime.withValues(alpha: 0.6)),
        ),
        Positioned(
          bottom: 56,
          left: 32,
          child: _dot(6, _lime.withValues(alpha: 0.4)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 56),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _lime.withValues(alpha: 0.3)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          offset: const Offset(0, 6),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.shopping_basket_outlined,
                      color: _lime,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Ohana',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Expanded(
                child: Row(
                  children: [
                    const Expanded(
                      flex: 7,
                      child: Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welcome back.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Your business, your numbers, your control.',
                              style: TextStyle(
                                color: _lime,
                                fontSize: 15,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Expanded(
                      flex: 5,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _RetailIllustration(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _dot(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _HeroBackground extends StatelessWidget {
  const _HeroBackground();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_forest, Color(0xFF1E4D3B), _emerald],
          stops: [0, 0.54, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.82, -0.55),
            radius: 0.82,
            colors: [_lime.withValues(alpha: 0.16), Colors.transparent],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.75, 0.95),
              radius: 0.9,
              colors: [_emerald.withValues(alpha: 0.72), Colors.transparent],
            ),
          ),
        ),
      ),
    );
  }
}

class _RetailIllustration extends StatelessWidget {
  const _RetailIllustration();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const RadialGradient(
        colors: [Colors.black, Colors.black, Colors.transparent],
        stops: [0, 0.52, 1],
      ).createShader(bounds),
      child: Image.asset(
        'design/hero.png',
        width: 160,
        height: 160,
        fit: BoxFit.cover,
        semanticLabel: 'Emerald shopping basket with lime retail crates',
      ),
    );
  }
}
