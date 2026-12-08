/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 24/noviembre/2026
 * @modificado 24/noviembre/2026
 * @descripción Configura el arranque, el tema y las dependencias principales de la app.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'services/api_service.dart';
import 'services/organizer_api_service.dart';
import 'services/organizer_session_service.dart';
import 'services/provider_api_service.dart';
import 'services/venue_owner_api_service.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        Provider<ApiService>(
          create: (_) => ApiService(),
          dispose: (_, apiService) => apiService.dispose(),
        ),
        Provider<OrganizerSessionService>(
          create: (_) => OrganizerSessionService(),
        ),
        Provider<OrganizerApiService>(
          create: (_) => OrganizerApiService(),
          dispose: (_, organizerApi) => organizerApi.dispose(),
        ),
        Provider<ProviderApiService>(
          create: (_) => ProviderApiService(),
          dispose: (_, providerApi) => providerApi.dispose(),
        ),
        Provider<VenueOwnerApiService>(
          create: (_) => VenueOwnerApiService(),
          dispose: (_, venueOwnerApi) => venueOwnerApi.dispose(),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bigbitbyte',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3B82F6),
        ), // Azul Bigbitbyte
        useMaterial3: true,
        fontFamily: 'Arial', // Según tu manual
      ),
      home: const HomeScreen(),
    );
  }
}
