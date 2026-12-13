import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import 'widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _register = false;
  bool _busy = false;

  String _err(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'البريد أو كلمة المرور غير صحيحة';
        case 'email-already-in-use':
          return 'البريد ده عنده حساب بالفعل — سجّل دخول';
        case 'weak-password':
          return 'كلمة المرور ضعيفة (6 حروف على الأقل)';
        case 'invalid-email':
          return 'البريد غير صحيح';
      }
      return e.message ?? e.code;
    }
    return e.toString();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final s = storeOf(context, listen: false);
    try {
      if (_register) {
        await s.register(_email.text, _pass.text);
      } else {
        await s.signIn(_email.text, _pass.text);
      }
    } catch (e) {
      if (mounted) toast(context, _err(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Icon(Icons.water_drop, size: 56, color: cs.primary),
                    const SizedBox(height: 8),
                    Text('RIVERA',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold, color: cs.primary)),
                    const Text('نظام إدارة العملاء والصيانة', textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    TextIn(_email, 'البريد الإلكتروني',
                        keyboard: TextInputType.emailAddress, validator: requiredField),
                    const SizedBox(height: 12),
                    TextIn(_pass, 'كلمة المرور', obscure: true, validator: requiredField),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_register ? 'إنشاء الحساب' : 'تسجيل الدخول'),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _register = !_register),
                      child: Text(_register
                          ? 'عندي حساب — تسجيل الدخول'
                          : 'أول مرة؟ إنشاء حساب (بالبريد اللي المدير أضافه)'),
                    ),
                    if (!_register)
                      TextButton(
                        onPressed: () async {
                          if (_email.text.trim().isEmpty) {
                            toast(context, 'اكتب البريد الأول', error: true);
                            return;
                          }
                          await runSave(context,
                              () => storeOf(context, listen: false).resetPassword(_email.text),
                              done: 'تم إرسال رابط تغيير كلمة المرور على بريدك');
                        },
                        child: const Text('نسيت كلمة المرور؟'),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NotAuthorizedScreen extends StatefulWidget {
  const NotAuthorizedScreen({super.key});
  @override
  State<NotAuthorizedScreen> createState() => _NotAuthorizedScreenState();
}

class _NotAuthorizedScreenState extends State<NotAuthorizedScreen> {
  final _name = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final inactive = s.state == AuthState.inactive;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.lock_outline, size: 48, color: Theme.of(context).colorScheme.error),
                const SizedBox(height: 12),
                Text(
                  inactive
                      ? 'حسابك موقوف. كلّم المدير.'
                      : s.canBootstrap
                          ? 'مفيش مستخدمين في النظام لسه. تقدر تبدأ كأول مدير.'
                          : 'البريد ${s.authEmail} مش مضاف في المستخدمين. اطلب من المدير يضيفه.',
                  textAlign: TextAlign.center,
                ),
                if (s.canBootstrap && !inactive) ...[
                  const SizedBox(height: 16),
                  TextIn(_name, 'اسمك'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => runSave(
                        context,
                        () => s.bootstrapAsManager(
                            _name.text.trim().isEmpty ? 'المدير' : _name.text.trim()),
                        done: 'أهلًا بيك — انت المدير دلوقتي'),
                    child: const Text('ابدأ كمدير للنظام'),
                  ),
                ],
                const SizedBox(height: 12),
                TextButton(onPressed: s.signOut, child: const Text('تسجيل الخروج')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
