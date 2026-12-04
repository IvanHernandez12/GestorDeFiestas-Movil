/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 04/diciembre/2026
 * @descripción Registra invitados desde el código QR público de su categoría.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/api_service.dart';
import 'guest_invitation_screen.dart';

class CategoryRegistrationScreen extends StatefulWidget {
  const CategoryRegistrationScreen({
    required this.categoryData,
    required this.categoryToken,
    super.key,
  });

  final Map<String, dynamic> categoryData;
  final String categoryToken;

  @override
  State<CategoryRegistrationScreen> createState() =>
      _CategoryRegistrationScreenState();
}

class _CategoryRegistrationScreenState
    extends State<CategoryRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  Map<String, dynamic> get _category {
    final value = widget.categoryData['category'];
    return value is Map<String, dynamic> ? value : <String, dynamic>{};
  }

  Map<String, dynamic> get _event {
    final value = widget.categoryData['event'];
    return value is Map<String, dynamic> ? value : <String, dynamic>{};
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final invitation = await context
          .read<ApiService>()
          .registerGuestInCategory(
            widget.categoryToken,
            _nameController.text,
            _emailController.text,
          );
      final guest = invitation['guest'];
      final qrToken = guest is Map<String, dynamic>
          ? guest['qr_token']?.toString()
          : null;

      if (!mounted) {
        return;
      }
      if (qrToken == null || qrToken.isEmpty) {
        setState(() {
          _errorMessage = 'El servidor no devolvió el QR del invitado.';
        });
        return;
      }

      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              GuestInvitationScreen(data: invitation, qrToken: qrToken),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _errorMessage = 'No fue posible conectar con el servidor.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final eventName = _event['name']?.toString() ?? 'Evento';
    final categoryName = _category['name']?.toString() ?? 'Invitación grupal';

    return Scaffold(
      appBar: AppBar(title: const Text('Registro de invitado')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.group_add_outlined,
                          color: Color(0xFF2563EB),
                          size: 48,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          eventName,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Registro para $categoryName',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _nameController,
                          enabled: !_isSubmitting,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Nombre',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Ingresa tu nombre.'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _emailController,
                          enabled: !_isSubmitting,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _register(),
                          decoration: const InputDecoration(
                            labelText: 'Correo electrónico (opcional)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            if (email.isNotEmpty &&
                                !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                    .hasMatch(email)) {
                              return 'Ingresa un correo válido.';
                            }
                            return null;
                          },
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFFB91C1C)),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _isSubmitting ? null : _register,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            minimumSize: const Size.fromHeight(54),
                          ),
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Registrarme'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
