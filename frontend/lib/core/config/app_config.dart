class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000',
  );
  static const proMonthlyProductId = 'diffmate_pro_monthly';
  static const proMonthlyPriceLabel = r'$10/month';
}
