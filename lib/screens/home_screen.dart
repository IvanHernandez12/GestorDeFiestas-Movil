/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 24/noviembre/2026
 * @modificado 24/noviembre/2026
 * @descripción Permite escanear o ingresar un token para abrir una invitación.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/api_service.dart';
import '../services/organizer_session_service.dart';
import 'auth/role_router.dart';
import 'category_registration_screen.dart';
import 'guest_invitation_screen.dart';
import 'organizer/organizer_login_screen.dart';
import 'scanner_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _tokenController = TextEditingController();
  bool _isLoading = false;
  bool _isOpeningOrganizer = false;
  String? _errorMessage;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _continueWithInvitation() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final apiService = context.read<ApiService>();
      final token = _tokenController.text.trim();
      Map<String, dynamic> invitation;

      try {
        invitation = await apiService.getGuestByQrToken(token);
      } on ApiException catch (error) {
        if (error.statusCode != 404) {
          rethrow;
        }

        final category = await apiService.getCategoryByToken(token);
        if (!mounted) {
          return;
        }

        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => CategoryRegistrationScreen(
              categoryData: category,
              categoryToken: token,
            ),
          ),
        );
        return;
      }

      if (!mounted) {
        return;
      }

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              GuestInvitationScreen(data: invitation, qrToken: token),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage = 'No fue posible conectar con el servidor.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _scanQrCode() async {
    final scannedValue = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const ScannerScreen()),
    );

    if (scannedValue == null || !mounted) {
      return;
    }

    _tokenController.text = _extractToken(scannedValue);
    await _continueWithInvitation();
  }

  String _extractToken(String scannedValue) {
    final value = scannedValue.trim();
    final uri = Uri.tryParse(value);

    if (uri != null && uri.hasScheme && uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.last;
    }

    return value;
  }

  Future<void> _openOrganizerAccess() async {
    if (_isOpeningOrganizer || _isLoading) {
      return;
    }

    setState(() => _isOpeningOrganizer = true);
    try {
      final session = await context
          .read<OrganizerSessionService>()
          .loadSession();
      if (!mounted) {
        return;
      }

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => session != null && session.token.isNotEmpty
              ? buildScreenForSession(session)
              : const OrganizerLoginScreen(),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isOpeningOrganizer = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const brandBlue = Color(0xFF3B82F6);

    return Scaffold(
      appBar: AppBar(title: const Text('Bigbitbyte')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                color: Colors.white,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.confirmation_number_outlined,
                        color: brandBlue,
                        size: 52,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Consulta tu invitación',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Escanea el código de tu invitación o pega el token para consultar los detalles del evento.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _isLoading ? null : _scanQrCode,
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: const Text('Escanear código QR'),
                        style: FilledButton.styleFrom(
                          backgroundColor: brandBlue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(58),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Row(
                        children: [
                          Expanded(child: Divider()),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text('o ingresa el token'),
                          ),
                          Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _tokenController,
                        enabled: !_isLoading,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.go,
                        onSubmitted: (_) => _continueWithInvitation(),
                        decoration: const InputDecoration(
                          labelText: 'Token de invitación',
                          hintText: 'Pega aquí tu token',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.qr_code_2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _isLoading ? null : _continueWithInvitation,
                        style: FilledButton.styleFrom(
                          backgroundColor: brandBlue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Continuar',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFB91C1C)),
                        ),
                      ],
                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: (_isLoading || _isOpeningOrganizer)
                            ? null
                            : _openOrganizerAccess,
                        icon: _isOpeningOrganizer
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text(
                          'Iniciar sesión (Organizador / Proveedor / Salón)',
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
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
