class AppConfig {
  // Supabase Configuration
  // TODO: Replace with your Supabase project URL and anonymous key
  static const String supabaseUrl = 'https://fznlbmsymluhwjgmtvhq.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZ6bmxibXN5bWx1aHdqZ210dmhxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgxMTk5NTIsImV4cCI6MjA5MzY5NTk1Mn0.Sg7STxBHI2tzwK5LCFPryw6AANRkKwGi4-iqA4-hrt4';

  // App Configuration
  static const String appName = 'DUMI';
  static const String appVersion = '1.0.0';

  // Location Configuration
  static const int locationUpdateIntervalSeconds = 30;
  static const double locationAccuracyMeters = 50.0;

  // Map Configuration
  static const double mapDefaultLatitude = -11.6637;
  static const double mapDefaultLongitude = 27.4833;
  static const double mapDefaultZoom = 15.0;

  // API Configuration
  static const int requestTimeoutSeconds = 30;
  static const int maxRetries = 3;
}
