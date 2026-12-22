class AppConstants {
  // BLE ESP32 Defaults (Configurable in Settings)
  // Standard Environmental Sensing or Custom Nordic UART / Health UUIDs
  static const String defaultBleServiceUuid =
      '4fafc201-1fb5-459e-8fcc-c5c9c331914b';
  static const String defaultBleCharacteristicUuid =
      'beb5483e-36e1-4688-b7f5-ea07361b26a8';
  static const String defaultDeviceNamePrefix = 'MindTwin';

  // FastAPI Backend Base URL & Routes (matching AI model module/backend/main.py)
  static const String productionApiBaseUrl =
      String.fromEnvironment('MINDTWIN_API_BASE_URL');
  static const String defaultApiBaseUrl = 'http://10.0.2.2:8000'; // Android emulator host loopback
  static const String defaultWebOrDesktopApiBaseUrl = 'http://127.0.0.1:8000';
  static const String endpointRoot = '/';
  static const String endpointHealth = '/health';
  static const String endpointChat = '/api/chat';
  static const String endpointCompanionChat = '/api/companion/chat';

  // Gemini API Proxy or Direct Endpoint
  static const String geminiModel = 'gemini-3-flash-preview';
  static const List<String> geminiFallbackModels = [
    'gemini-3-flash-preview',
    'gemini-3.1-flash-lite-preview',
  ];

  // Storage Keys
  static const String keyAuthToken = 'auth_token';
  static const String keyUserId = 'user_id';
  static const String keyUserName = 'user_name';
  static const String keyUserEmail = 'user_email';
  static const String keyUserLanguage = 'user_language';
  static const String keyDemoModeEnabled = 'demo_mode_enabled';
  static const String keyThemeMode = 'theme_mode';
  static const String keyBleServiceUuid = 'ble_service_uuid';
  static const String keyBleCharUuid = 'ble_char_uuid';
  static const String keyBlePrefix = 'ble_prefix';
  static const String keyApiBaseUrl = 'api_base_url';
  static const String keyGeminiApiKey = 'gemini_api_key';
  static const String keyNotificationsEnabled = 'notifications_enabled';

  // Crisis Resources for Mindy
  static const String crisisHelpText =
      'If you or someone you know is in immediate crisis, free and confidential support is available 24/7:\n'
      '• Tele-MANAS (India Mental Health Helpline): 14416 or 1800-891-4416\n'
      '• Vandrevala Foundation Helpline: +91 9999 666 555\n'
      '• Kiran Mental Health Helpline: 1800-599-0019\n'
      '• Emergency: 112\n\n'
      'Please reach out to a trusted professional, friend, or family member.';
}

