/// Base URL of the PHP API (the same backend as the website).
///
/// Change it here, or pass it when building without editing code:
///   flutter build apk --release --dart-define=API_BASE=https://yourdomain.com/api
///
/// - Real phone on the same Wi-Fi as your PC (XAMPP): 'http://<PC-IP>/building/api'
///   (find the PC IP with `ipconfig` -> IPv4 Address)
/// - Android emulator + XAMPP:                         'http://10.0.2.2/building/api'
/// - Live server:                                      'https://yourdomain.com/api'
const String kApiBase = String.fromEnvironment(
  'API_BASE',
  defaultValue: 'http://192.168.31.244/building/api',
);

/// Builds a full URL for images stored by the API (e.g. uploads/astrologers/abc.jpg).
String imageUrl(String? path) {
  if (path == null || path.isEmpty) return '';
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  return '$kApiBase/${path.startsWith('/') ? path.substring(1) : path}';
}
