import 'package:flutter/material.dart';
import 'package:pimbi/components/app_notification.dart';
import 'package:pimbi/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RecuperarSenha extends StatefulWidget {
  const RecuperarSenha({super.key});

  @override
  State<RecuperarSenha> createState() => _RecuperarSenhaState();
}

class _RecuperarSenhaState extends State<RecuperarSenha> {
  final _emailController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final email = _emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      showAppNotification(context, type: NotificationType.error,
          message: 'Digite um e-mail válido.');
      return;
    }
    setState(() => _loading = true);
    try {
      await PimbiSupabase.sendPasswordReset(email);
      if (!mounted) return;
      showAppNotification(context, type: NotificationType.success,
          message: 'Se a conta existir, você receberá um e-mail para redefinir a senha.');
      Navigator.pop(context);
    } on AuthException catch (error) {
      if (!mounted) return;
      showAppNotification(context, type: NotificationType.error, message: error.message);
    } catch (_) {
      if (!mounted) return;
      showAppNotification(context, type: NotificationType.error,
          message: 'Não foi possível enviar o e-mail. Tente novamente.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar senha')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Image.asset('assets/images/pimbi-logo-escrita.png', height: 72),
              const SizedBox(height: 28),
              const Text('Esqueceu sua senha?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text('Informe o e-mail da sua conta. Enviaremos um link para criar uma nova senha.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 28),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: _loading ? null : _enviar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF2028),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: Text(_loading ? 'Enviando...' : 'Enviar link de recuperação'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
