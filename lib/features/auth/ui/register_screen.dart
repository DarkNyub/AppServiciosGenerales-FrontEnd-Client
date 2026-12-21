import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../catalogos/data/catalogos_repository.dart';
import '../providers/auth_provider.dart';
import '../providers/auth_state.dart';

/// Pantalla de registro rápido de cliente con soporte de continuidad hacia una actividad pendiente.
///
/// Contexto: App Cliente - Alta de nuevo cliente desde Mi cuenta o desde selección de servicio.
/// Reglas UI/Negocio: Si existe `actividadPendiente`, la reenvía al cambiar a `/login` o redirige a `/solicitar-cita` tras el registro.
class RegisterScreen extends ConsumerStatefulWidget {
  final Actividad? actividadPendiente;

  const RegisterScreen({super.key, this.actividadPendiente});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _telefonoCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  InputDecoration _inputStyle(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        AppFeedback.error(context, next.error!);
      }
    });

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.grey[50],
        elevation: 0,
        leading: const CustomBackButton(),
        title: const Text(
          'Crea tu cuenta',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          physics: const BouncingScrollPhysics(),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.actividadPendiente != null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.blue),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Regístrate rápido para solicitar: ${widget.actividadPendiente!.nombre}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                TextFormField(
                  controller: _nombreCtrl,
                  decoration: _inputStyle(
                    'Nombre Completo',
                    Icons.person_outline,
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Ingresa tu nombre'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _telefonoCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: _inputStyle(
                    'Teléfono / WhatsApp',
                    Icons.phone_outlined,
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Ingresa tu teléfono'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _inputStyle(
                    'Correo Electrónico',
                    Icons.email_outlined,
                  ),
                  validator: (v) => v == null || !v.contains('@')
                      ? 'Ingresa un correo válido'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: _inputStyle('Contraseña', Icons.lock_outline),
                  validator: (v) =>
                      v == null || v.length < 6 ? 'Mínimo 6 caracteres' : null,
                ),
                const SizedBox(height: 28),
                authState.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : FilledButton(
                        onPressed: () async {
                          if (_formKey.currentState!.validate()) {
                            final success = await ref
                                .read(authProvider.notifier)
                                .registrarCliente(
                                  nombreCompleto: _nombreCtrl.text.trim(),
                                  email: _emailCtrl.text.trim(),
                                  password: _passCtrl.text.trim(),
                                  telefono: _telefonoCtrl.text.trim(),
                                );

                            if (success && context.mounted) {
                              if (widget.actividadPendiente != null) {
                                context.pushReplacement(
                                  '/solicitar-cita',
                                  extra: widget.actividadPendiente,
                                );
                              } else {
                                context.go('/home');
                              }
                            }
                          }
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Registrarme y Continuar',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.pushReplacement(
                    '/login',
                    extra: widget.actividadPendiente,
                  ),
                  child: const Text('¿Ya tienes cuenta? Inicia sesión aquí'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
