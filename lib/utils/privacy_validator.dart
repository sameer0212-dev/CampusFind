/// Offline regex-based validator that hard-blocks sensitive personal or
/// financial data from being posted in public item titles or descriptions.
class PrivacyValidator {
  PrivacyValidator._();

  static final RegExp _cnicRegex = RegExp(r'\b\d{5}-?\d{7}-?\d\b');
  static final RegExp _labeledCnicRegex = RegExp(
    r'\bcnic\b[^0-9\n]{0,20}\d[\d -]{6,15}',
    caseSensitive: false,
  );
  static final RegExp _cardNumberRegex = RegExp(r'\b(?:\d[ -]*?){13,16}\b');
  static final RegExp _expiryRegex = RegExp(
    r'\b(0[1-9]|1[0-2])\/?([0-9]{2}|[0-9]{4})\b',
  );
  static final RegExp _cardContextRegex = RegExp(
    r'\b(card|visa|mastercard|debit|credit|atm|exp|expiry|expires|valid)\b',
    caseSensitive: false,
  );
  static final RegExp _cvvPinRegex = RegExp(
    r'\b(cvv|cvc|pin)\s*[:#-]?\s*\d{3,4}\b',
    caseSensitive: false,
  );
  static final RegExp _pkPhoneRegex = RegExp(r'\b(\+92|0)?3\d{2}-?\d{7}\b');

  /// Returns a list of human-readable privacy violations found in [text].
  /// An empty list means no sensitive patterns were detected.
  static List<String> findViolations(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const <String>[];

    final violations = <String>[];

    if (_cnicRegex.hasMatch(trimmed) || _labeledCnicRegex.hasMatch(trimmed)) {
      violations.add('CNIC number detected (remove CNIC digits).');
    }
    if (_cardNumberRegex.hasMatch(trimmed)) {
      violations.add('Credit/debit card number detected.');
    }
    if (_expiryRegex.hasMatch(trimmed) &&
        (_cardContextRegex.hasMatch(trimmed) ||
            _cardNumberRegex.hasMatch(trimmed))) {
      violations.add('Card expiry date detected.');
    }
    if (_cvvPinRegex.hasMatch(trimmed)) {
      violations.add('CVV, CVC, or PIN hint detected.');
    }
    if (_pkPhoneRegex.hasMatch(trimmed)) {
      violations.add('Pakistani mobile phone number detected.');
    }

    return violations;
  }
}
