class ApiConfig {
  /// Base URL for the Hosted Hugging Face Space Python Flask backend
  static const String baseUrl = 'https://tempo127-lastpawn.hf.space';

  /// Fallback local development URL (Android Emulator uses 10.0.2.2, Web/Desktop uses localhost)
  static const String localBaseUrl = 'http://10.0.2.2:7860';

  /// Active HTTP base endpoint
  static String get httpBaseUrl => baseUrl;

  /// Active WebSocket endpoint for Socket.IO
  static String get wsBaseUrl => baseUrl;

  /// Endpoint paths
  static const String botMoveEndpoint = '/api/v1/bot/move';
  static const String analyzeEndpoint = '/api/v1/analyze';
  static const String healthEndpoint = '/health';
}
