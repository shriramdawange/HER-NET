/// Single source of truth for the public Jitsi instance and room naming.
/// Must stay identical to the server convention used in start-emergency.
abstract final class JitsiRoom {
  static const String meetUrl = 'https://meet.jit.si';
  static String nameFor(String emergencyId) => 'hernet-emergency-$emergencyId';
  static String urlFor(String emergencyId) => '$meetUrl/${nameFor(emergencyId)}';
}