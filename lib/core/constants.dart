/// App-wide settings. Change these to suit your business.
class AppConfig {
  static const String appName = 'PayAt';
  static const String tagline = 'Payment collection dashboard';

  /// The admin account. This email sees every entry from every user.
  /// Create this user in Firebase Console → Authentication → Users.
  static const String adminEmail = 'admin@gmail.com';

  /// Currency shown in the app. The PDF uses [pdfCurrency] because the
  /// built-in PDF font has no ₹ glyph.
  static const String currency = '₹';
  static const String pdfCurrency = 'Rs.';

  static const List<String> paymentModes = [
    'Cash',
    'UPI',
    'Card',
    'Bank Transfer',
    'Cheque',
    'Other',
  ];

  /// Firestore collection that holds the entries.
  static const String collection = 'payments';
}
