import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final configured = supabaseUrl.startsWith('https://') &&
      publishableKey.isNotEmpty &&
      !publishableKey.contains('REPLACE_ME');
  if (configured) {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: publishableKey,
      authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.pkce),
    );
  }
  runApp(HerNetApp(isConfigured: configured));
}
