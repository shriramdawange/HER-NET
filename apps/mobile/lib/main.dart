import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'core/push_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://gdqpwnhqvfebxaihkmfm.supabase.co',
  );
  const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_Lw-p8mW-r6nyJv0tLKv6bg_wwUOC9Vt',
  );
  final configured =
      supabaseUrl.startsWith('https://') &&
      publishableKey.startsWith('sb_publishable_');
  if (configured) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: publishableKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    if (defaultTargetPlatform == TargetPlatform.android) {
      await PushNotificationService.instance.initialize();
    }
  }
  runApp(HerNetApp(isConfigured: configured));
}
