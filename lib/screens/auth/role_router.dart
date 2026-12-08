/*
 * @empresa Bigbitbyte
 * @descripción Enrutador de pantalla inicial según el rol autenticado del usuario.
 */

import 'package:material_ui/material_ui.dart';

import '../../models/organizer_models.dart';
import '../organizer/organizer_events_screen.dart';
import '../provider/provider_home_screen.dart';
import '../venue/venue_owner_events_screen.dart';

Widget buildScreenForSession(OrganizerAuthSession session) {
  if (session.user.isProvider) {
    return ProviderHomeScreen(session: session);
  }
  if (session.user.isVenueOwner) {
    return VenueOwnerEventsScreen(session: session);
  }
  return OrganizerEventsScreen(session: session);
}
