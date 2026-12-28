import 'dart:async';
import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

/// Result of Gemini's privacy inspection on a found-item photo.
class PhotoPrivacyResult {
  const PhotoPrivacyResult({
    required this.hasSensitiveInfo,
    required this.forceBlur,
    required this.reason,
    this.usedFallback = false,
  });

  final bool hasSensitiveInfo;
  final bool forceBlur;
  final String reason;
  final bool usedFallback;
}

/// Result of Gemini's verification-question & description quality check.
class VerificationQualityResult {
  const VerificationQualityResult({
    required this.hasSensitiveText,
    required this.textReason,
    required this.isSpoilable,
    required this.suggestion,
    this.usedFallback = false,
  });

  final bool hasSensitiveText;
  final String textReason;
  final bool isSpoilable;
  final String suggestion;
  final bool usedFallback;
}

/// Uses Gemini via Firebase AI Logic (with App Check active) to inspect found-item
/// photos for sensitive info and verify that verification questions aren't spoilable.
class AiSafetyService {
  AiSafetyService({
    FirebaseAI? firebaseAI,
    GenerativeModel? model,
  })  : _firebaseAIOverride = firebaseAI,
        _modelOverride = model;

  static const String defaultModelName = 'gemini-3.5-flash-lite';
  static const Duration _requestTimeout = Duration(seconds: 25);

  final FirebaseAI? _firebaseAIOverride;
  final GenerativeModel? _modelOverride;
  GenerativeModel? _cachedModel;

  GenerativeModel _resolveModel() {
    if (_modelOverride != null) return _modelOverride;
    if (_cachedModel != null) return _cachedModel!;

    final ai = _firebaseAIOverride ?? FirebaseAI.googleAI();
    _cachedModel = ai.generativeModel(
      model: defaultModelName,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
      ),
    );
    return _cachedModel!;
  }

  /// Checks a `found` item's photo for sensitive information.
  ///
  /// Falls back gracefully on quota/network errors (auto-blurring ID/bank card
  /// categories when [category] is provided).
  Future<PhotoPrivacyResult> checkFoundItemPhoto(
    Uint8List imageBytes, {
    String? category,
  }) async {
    const prompt = '''
You are a privacy & safety reviewer for CampusFind, a university lost-and-found app.
Inspect this photo of a FOUND item and decide if it must be blurred on the public feed.

Policy:
- ALLOWED clear: A person's face/photo on a CNIC or Student ID card, full name (if shown alone without sensitive numbers), University Registration / Roll ID (e.g., 2501388).
- MUST BLUR (hasSensitiveInfo: true, forceBlur: true):
  * ANY credit, debit, or ATM card photo (always blur by default regardless of whether digits are hidden)
  * CNIC number, home address, card number, CVV, expiry date
  * Phone numbers, personal emails
  * Passports, driver's licenses, vehicle registration documents
  * Visible QR codes or barcodes on ID cards or passes
  * Lockscreen notifications, OTPs, or private chats

Return ONLY a valid JSON object:
{
  "hasSensitiveInfo": boolean,
  "forceBlur": boolean,
  "reason": "short 1-sentence explanation for the student"
}
''';

    try {
      final model = _resolveModel();
      final response = await model
          .generateContent(<Content>[
            Content.multi(<Part>[
              TextPart(prompt),
              InlineDataPart('image/jpeg', imageBytes),
            ]),
          ])
          .timeout(_requestTimeout);

      final raw = response.text;
      if (raw == null || raw.trim().isEmpty) {
        return _photoFallback(category);
      }

      final decoded = _decodeJsonMap(raw);
      return PhotoPrivacyResult(
        hasSensitiveInfo: decoded['hasSensitiveInfo'] == true,
        forceBlur: decoded['forceBlur'] == true,
        reason: (decoded['reason'] as String? ?? '').trim().isNotEmpty
            ? (decoded['reason'] as String).trim()
            : 'Sensitive information detected in photo.',
      );
    } catch (e, st) {
      _cachedModel = null;
      debugPrint('AI ERROR: $e\n$st');
      return _photoFallback(category);
    }
  }

  PhotoPrivacyResult _photoFallback(String? category) {
    final lower = (category ?? '').toLowerCase();
    final isCardCategory =
        lower.contains('id card') || lower.contains('wallet');
    if (isCardCategory) {
      return const PhotoPrivacyResult(
        hasSensitiveInfo: true,
        forceBlur: true,
        reason:
            'AI check unavailable; blurring photo by default for ID/card safety.',
        usedFallback: true,
      );
    }
    return const PhotoPrivacyResult(
      hasSensitiveInfo: false,
      forceBlur: false,
      reason: '',
      usedFallback: true,
    );
  }

  /// Checks whether a `found` item's public description leaks sensitive text
  /// or whether its verification question can be answered from the public post.
  Future<VerificationQualityResult> checkVerificationQuality({
    required String category,
    required String description,
    required String verificationQuestion,
    Uint8List? imageBytes,
  }) async {
    final prompt = '''
You are a safety & anti-fraud reviewer for CampusFind, a university lost-and-found app.
Review this FOUND item submission:
- Category: "$category"
- Public Description: "$description"
- Verification Question: "$verificationQuestion"

Check two things:
1. Does the public description contain ANY sensitive personal/financial info—such as a CNIC / national ID number (even partial or incomplete), credit/debit card number, phone number, home address, bank/IBAN/Easypaisa/JazzCash account number, hostel room with full name, or password/PIN?
2. If a verification question is provided, can someone answer it JUST by looking at the uploaded photo (if attached) or reading the public description? Specifically catch giveaway questions on ID/Student Card posts (e.g., "What is your name?" or "What is your reg ID?" when visible on the card).

Return ONLY a valid JSON object:
{
  "hasSensitiveText": boolean,
  "textReason": "short explanation if hasSensitiveText is true, else empty string",
  "isSpoilable": boolean,
  "suggestion": "actionable suggestion to tighten the question if isSpoilable is true, else empty string"
}
''';

    try {
      final model = _resolveModel();
      final parts = <Part>[TextPart(prompt)];
      if (imageBytes != null) {
        parts.add(InlineDataPart('image/jpeg', imageBytes));
      }

      final response = await model
          .generateContent(<Content>[Content.multi(parts)])
          .timeout(_requestTimeout);

      final raw = response.text;
      if (raw == null || raw.trim().isEmpty) {
        return _verificationFallback();
      }

      final decoded = _decodeJsonMap(raw);
      return VerificationQualityResult(
        hasSensitiveText: decoded['hasSensitiveText'] == true,
        textReason: (decoded['textReason'] as String? ?? '').trim(),
        isSpoilable: decoded['isSpoilable'] == true,
        suggestion: (decoded['suggestion'] as String? ?? '').trim(),
      );
    } catch (e, st) {
      _cachedModel = null;
      debugPrint('AI ERROR: $e\n$st');
      return _verificationFallback();
    }
  }

  VerificationQualityResult _verificationFallback() {
    return const VerificationQualityResult(
      hasSensitiveText: false,
      textReason: '',
      isSpoilable: false,
      suggestion: '',
      usedFallback: true,
    );
  }

  static Map<String, dynamic> _decodeJsonMap(String rawText) {
    var cleaned = rawText.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    final decoded = jsonDecode(cleaned);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const FormatException('Expected JSON object from Gemini.');
  }
}
