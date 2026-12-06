import 'package:pimbi/pages/recuperarSenha.dart';
import 'package:flutter/material.dart';
import 'package:pimbi/components/authHeader.dart';
import 'package:pimbi/components/button.dart';
import 'package:pimbi/components/customTextForm.dart';
import 'package:pimbi/pages/cadastrar.dart';
import 'package:pimbi/components/app_notification.dart';
import 'package:pimbi/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    final email = _emailController.text.trim();
    final senha = _senhaController.text;

    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      showAppNotification(context, type: NotificationType.error,
          message: 'Digite um e-mail válido');
      return;
    }
    if (senha.length < 6) {
      showAppNotification(context, type: NotificationType.error,
          message: 'A senha deve ter pelo menos 6 caracteres');
      return;
    }

    setState(() => _loading = true);
    try {
      await PimbiSupabase.signIn(email: email, password: senha);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context, '/inicio', (route) => false, arguments: true,
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      final message = error.message.toLowerCase().contains('email not confirmed')
          ? 'Confirme seu e-mail antes de entrar.'
          : 'E-mail ou senha incorretos.';
      showAppNotification(context, type: NotificationType.error, message: message);
    } catch (_) {
      if (!mounted) return;
      showAppNotification(context, type: NotificationType.error,
          message: 'Não foi possível entrar. Verifique sua conexão.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _notificacaoMostrada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_notificacaoMostrada) return;

    final arguments = ModalRoute.of(context)?.settings.arguments;

    if (arguments == true) {
      _notificacaoMostrada = true;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        showAppNotification(
          context,
          type: NotificationType.success,
          message: "Cadastro realizado com sucesso!",
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              AuthHeader(
                logoEscrita: 'assets/images/pimbi-logo-escrita.png',
                titulo: 'Bem-Vindo de volta!',
                subtitulo: 'Faça login para continuar',
                logoApple: 'assets/images/apple-pimbi-happy-abu.png',
              ),
              CustomTextForm(
                label: 'E-mail',
                icon: Icons.email,
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              CustomTextForm(
                label: 'Senha',
                icon: Icons.lock,
                isObscure: true,
                controller: _senhaController,
              ),
              const SizedBox(height: 24),
              Button(
                label: _loading ? "Entrando..." : "Entrar",
                onPressed: _loading ? null : _entrar,
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RecuperarSenha(),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  enabledMouseCursor: SystemMouseCursors.click,
                  overlayColor: Colors.black,
                ),
                child: const Text(
                  "Esqueci minha senha",
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Expanded(
                    child: Divider(
                      indent: 30,
                      endIndent: 10,
                    ),
                  ),
                  Text(
                    "Ou continue com",
                    style: TextStyle(
                      color: Color.fromARGB(255, 99, 99, 99),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      indent: 10,
                      endIndent: 30,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: () {},
                    mouseCursor: SystemMouseCursors.click,
                    style: ButtonStyle(
                      elevation: WidgetStateProperty.all(1.0),
                      shadowColor: WidgetStateProperty.all(Colors.black),
                      backgroundColor: WidgetStateProperty.all(Colors.white),
                    ),
                    icon: Image.asset(
                      'assets/images/google-logo.png',
                      width: 35,
                      height: 35,
                    ),
                  ),
                  const SizedBox(width: 30),
                  IconButton(
                    onPressed: () {},
                    mouseCursor: SystemMouseCursors.click,
                    style: ButtonStyle(
                      elevation: WidgetStateProperty.all(1.0),
                      shadowColor: WidgetStateProperty.all(Colors.black),
                      backgroundColor: WidgetStateProperty.all(Colors.white),
                    ),
                    icon: Image.asset(
                      'assets/images/apple-logo.png',
                      width: 35,
                      height: 35,
                    ),
                  ),
                  const SizedBox(width: 30),
                  IconButton(
                    onPressed: () {},
                    mouseCursor: SystemMouseCursors.click,
                    style: ButtonStyle(
                      elevation: WidgetStateProperty.all(1.0),
                      shadowColor: WidgetStateProperty.all(Colors.black),
                      backgroundColor: WidgetStateProperty.all(Colors.white),
                    ),
                    icon: Image.asset(
                      'assets/images/facebook-logo.png',
                      width: 35,
                      height: 35,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Não tem uma conta?",
                    style: TextStyle(
                      color: Color.fromARGB(255, 99, 99, 99),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const CadastrarPage(),
                        ),
                      );
                    },
                    child: const Text(
                      "Cadastre-se",
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}