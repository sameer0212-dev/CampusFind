import 'dart:async';
import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import '../models/lost_found_item.dart';

/// Thrown when Gemini AI is unavailable, times out, or returns invalid JSON.
class AiServiceException implements Exception {
  const AiServiceException([
    this.message = 'AI service unavailable right now. Please try again.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Structured draft fields returned by [AiMatchingService.suggestItemDraft].
class ItemDraftSuggestion {
  const ItemDraftSuggestion({
    required this.suggestedCategory,
    required this.suggestedLocation,
    required this.cleanedTitle,
    required this.improvedDescription,
  });

  final String suggestedCategory;
  final String suggestedLocation;
  final String cleanedTitle;
  final String improvedDescription;
}

/// Ranked potential match returned by [AiMatchingService.findPotentialMatches].
class AiItemMatch {
  const AiItemMatch({
    required this.itemId,
    required this.confidenceScore,
    required this.reason,
    this.item,
  });

  final String itemId;
  final int confidenceScore;
  final String reason;
  final LostFoundItem? item;
}

/// Uses Gemini via Firebase AI Logic for report auto-fill and smart matching.
class AiMatchingService {
  AiMatchingService({
    FirebaseAI? firebaseAI,
    GenerativeModel? model,
    Future<String?> Function(String prompt)? generateText,
  }) : _firebaseAIOverride = firebaseAI,
       _modelOverride = model,
       _generateTextOverride = generateText;

  static const String defaultModelName = 'gemini-3.5-flash-lite';
  static const Duration _requestTimeout = Duration(seconds: 35);

  final FirebaseAI? _firebaseAIOverride;
  final GenerativeModel? _modelOverride;
  final Future<String?> Function(String prompt)? _generateTextOverride;
  GenerativeModel? _cachedModel;

  GenerativeModel _resolveModel() {
    if (_modelOverride != null) {
      debugPrint('AI_TRACE: _resolveModel using _modelOverride');
      return _modelOverride;
    }
    if (_cachedModel != null) {
      debugPrint('AI_TRACE: _resolveModel using _cachedModel');
      return _cachedModel!;
    }

    debugPrint('AI_TRACE: _resolveModel initializing FirebaseAI.googleAI() model=$defaultModelName');
    final ai = _firebaseAIOverride ?? FirebaseAI.googleAI();
    _cachedModel = ai.generativeModel(
      model: defaultModelName,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
      ),
    );
    return _cachedModel!;
  }

  Future<String> _callGemini(String prompt) async {
    try {
      final String? rawOutput;
      if (_generateTextOverride != null) {
        debugPrint('AI_TRACE: _callGemini using _generateTextOverride');
        rawOutput = await _generateTextOverride(prompt).timeout(_requestTimeout);
      } else {
        debugPrint('AI_TRACE: _callGemini calling model.generateContent');
        final model = _resolveModel();
        final response = await model
            .generateContent(<Content>[Content.text(prompt)])
            .timeout(_requestTimeout);
        rawOutput = response.text;
      }

      if (rawOutput == null || rawOutput.trim().isEmpty) {
        debugPrint('AI_TRACE: _callGemini got null/empty rawOutput');
        throw const AiServiceException();
      }
      debugPrint('AI_TRACE: _callGemini returning ${rawOutput.length} chars');
      return rawOutput;
    } on AiServiceException catch (e) {
      debugPrint('AI_TRACE: _callGemini rethrowing AiServiceException: ${e.message}');
      rethrow;
    } catch (e, st) {
      _cachedModel = null;
      debugPrint('AI_TRACE: _callGemini catch error=$e');
      debugPrint('AI ERROR: $e\n$st');
      final lower = e.toString().toLowerCase();
      if (lower.contains('app check') ||
          lower.contains('appcheck') ||
          lower.contains('token is invalid') ||
          lower.contains('401')) {
        throw AiServiceException(
          kDebugMode
              ? 'App Check token invalid in debug mode. Copy the debug token from Chrome DevTools console and register it in Firebase Console > App Check.'
              : 'AI service verification failed. Please refresh and try again.',
        );
      }
      if (lower.contains('quota') ||
          lower.contains('rate') ||
          lower.contains('resource_exhausted') ||
          lower.contains('429')) {
        throw const AiServiceException(
          'AI matching quota reached right now. Please try again in a few minutes.',
        );
      }
      throw const AiServiceException();
    }
  }

  /// Converts rough student notes into structured draft fields using Gemini.
  Future<ItemDraftSuggestion> suggestItemDraft({
    required String rawText,
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      throw const AiServiceException(
        'Enter a few words in Title or Description before using AI Auto-Fill.',
      );
    }

    final prompt = '''
You are an assistant for CampusFind, a university lost-and-found app at Air University.
Convert the student's rough note into a clean, structured item report.

Allowed values for "suggestedCategory" (pick exactly one):
${jsonEncode(LostFoundItem.categories)}

Allowed values for "suggestedLocation" (pick exactly one):
${jsonEncode(LostFoundItem.campusLocations)}

Rules:
- "cleanedTitle": concise 3-8 word title (max 80 characters).
- "improvedDescription": polite, clear 1-3 sentence description (max 500 characters) without inventing new facts.
- Return ONLY a valid JSON object with keys: "suggestedCategory", "suggestedLocation", "cleanedTitle", "improvedDescription".

Student rough note:
"""
$trimmed
"""
''';

    final rawOutput = await _callGemini(prompt);

    final dynamic decoded;
    try {
      decoded = jsonDecode(_stripCodeFences(rawOutput));
    } catch (e, st) {
      debugPrint('AI ERROR: $e\n$st');
      throw const AiServiceException();
    }

    if (decoded is! Map<String, dynamic>) {
      throw const AiServiceException();
    }

    final category = _matchAllowedValue(
      decoded['suggestedCategory'] as String?,
      LostFoundItem.categories,
      'Other',
    );
    final location = _matchAllowedValue(
      decoded['suggestedLocation'] as String?,
      LostFoundItem.campusLocations,
      'Outside of University',
    );
    final title = _cleanBoundedText(
      decoded['cleanedTitle'] as String?,
      maxLength: 80,
    );
    final description = _cleanBoundedText(
      decoded['improvedDescription'] as String?,
      maxLength: 500,
    );

    if (title.isEmpty && description.isEmpty) {
      throw const AiServiceException();
    }

    return ItemDraftSuggestion(
      suggestedCategory: category,
      suggestedLocation: location,
      cleanedTitle: title,
      improvedDescription: description,
    );
  }

  /// Ranks opposite-type candidate items against [targetItem] using Gemini.
  Future<List<AiItemMatch>> findPotentialMatches({
    required LostFoundItem targetItem,
    required List<LostFoundItem> candidates,
  }) async {
    final oppositeType = targetItem.isLost
        ? LostFoundItem.typeFound
        : LostFoundItem.typeLost;

    final filtered = candidates
        .where(
          (candidate) =>
              candidate.id != targetItem.id &&
              candidate.type == oppositeType &&
              !candidate.isResolved &&
              !candidate.isArchived,
        )
        .toList();

    if (filtered.isEmpty) {
      debugPrint('AI_TRACE: findPotentialMatches filtered.isEmpty -> returning []');
      return const <AiItemMatch>[];
    }

    // Score candidates deterministically by relevance (category, location,
    // open status, keyword overlap, and date proximity) BEFORE capping at 25
    // so relevant older items are not missed.
    final ranked = _rankCandidatesByRelevance(targetItem, filtered);
    final shortlisted = ranked.take(25).toList();

    final candidateById = <String, LostFoundItem>{
      for (final item in shortlisted) item.id: item,
    };

    final targetPayload = _itemToPromptMap(targetItem);
    final candidatesPayload = shortlisted.map(_itemToPromptMap).toList();

    final prompt = '''
You are a smart matching engine for CampusFind, a university lost-and-found app.
Compare the target ${targetItem.type} item against the candidate $oppositeType items and rank the most plausible matches.

Target item:
${jsonEncode(targetPayload)}

Candidate items:
${jsonEncode(candidatesPayload)}

Scoring guidelines:
- "confidenceScore": integer from 0 to 100.
- Prioritize matching item description details, category, campusLocation, and open status.
- Penalize candidates that are already "resolved" or clearly describe a different object.
- Only include candidates with confidenceScore >= 20, sorted descending by confidenceScore.
- "reason": concise 1-sentence explanation (max 140 characters).
- Return ONLY a JSON array of objects with keys: "itemId", "confidenceScore", "reason".
''';

    final rawOutput = await _callGemini(prompt);

    final dynamic decoded;
    try {
      decoded = jsonDecode(_stripCodeFences(rawOutput));
    } catch (e, st) {
      debugPrint('AI_TRACE: findPotentialMatches jsonDecode failed');
      debugPrint('AI ERROR: $e\n$st');
      throw const AiServiceException();
    }

    final List<dynamic> rawList;
    if (decoded is List<dynamic>) {
      rawList = decoded;
    } else if (decoded is Map<String, dynamic> &&
        decoded['matches'] is List<dynamic>) {
      rawList = decoded['matches'] as List<dynamic>;
    } else {
      debugPrint('AI_TRACE: findPotentialMatches unexpected JSON shape: ${decoded.runtimeType}');
      throw const AiServiceException();
    }

    final parsedById = <String, AiItemMatch>{};
    for (final entry in rawList) {
      if (entry is! Map<String, dynamic>) continue;

      final itemId = (entry['itemId'] as String? ?? '').trim();
      final matchedItem = candidateById[itemId];
      if (matchedItem == null) continue;

      final rawScore = entry['confidenceScore'];
      final int? parsedScore = rawScore is num
          ? rawScore.round()
          : int.tryParse(rawScore?.toString() ?? '');
      if (parsedScore == null) continue;

      final score = parsedScore.clamp(0, 100);
      if (score <= 0) continue;

      final rawReason = (entry['reason'] as String? ?? '').trim();
      final reason = rawReason.isNotEmpty
          ? rawReason
          : 'Potential ${matchedItem.category} match near ${matchedItem.campusLocation}.';

      final existing = parsedById[itemId];
      if (existing == null || score > existing.confidenceScore) {
        parsedById[itemId] = AiItemMatch(
          itemId: itemId,
          confidenceScore: score,
          reason: reason,
          item: matchedItem,
        );
      }
    }

    if (parsedById.isEmpty && rawList.isNotEmpty) {
      throw const AiServiceException();
    }

    final results = parsedById.values.toList()
      ..sort((a, b) => b.confidenceScore.compareTo(a.confidenceScore));
    return results;
  }

  static String _stripCodeFences(String text) {
    var cleaned = text.trim();
    final fenceMatch = RegExp(
      r'^```(?:json)?\s*([\s\S]*?)\s*```$',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (fenceMatch != null) {
      cleaned = (fenceMatch.group(1) ?? '').trim();
    }
    return cleaned;
  }

  static String _matchAllowedValue(
    String? raw,
    List<String> allowed,
    String fallback,
  ) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return fallback;
    for (final option in allowed) {
      if (option.toLowerCase() == trimmed.toLowerCase()) {
        return option;
      }
    }
    return fallback;
  }

  static String _cleanBoundedText(String? raw, {required int maxLength}) {
    final normalized = (raw ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= maxLength) return normalized;
    return '${normalized.substring(0, maxLength - 1).trimRight()}…';
  }

  static List<LostFoundItem> _rankCandidatesByRelevance(
    LostFoundItem target,
    List<LostFoundItem> candidates,
  ) {
    final targetTokens = _extractKeywords('${target.title} ${target.description}');

    final scored = candidates.map((candidate) {
      var score = 0;
      if (candidate.category == target.category) {
        score += 50;
      }
      if (candidate.campusLocation == target.campusLocation) {
        score += 25;
      }
      if (candidate.isOpen) {
        score += 15;
      } else if (candidate.isClaimed) {
        score += 5;
      }

      if (targetTokens.isNotEmpty) {
        final candidateTokens = _extractKeywords(
          '${candidate.title} ${candidate.description}',
        );
        final overlap = targetTokens.intersection(candidateTokens).length;
        score += (overlap * 5).clamp(0, 20);
      }

      final dayDiff = target.incidentDate
          .difference(candidate.incidentDate)
          .inDays
          .abs();
      if (dayDiff <= 14) {
        score += 10;
      } else if (dayDiff <= 30) {
        score += 5;
      }

      return (item: candidate, score: score);
    }).toList();

    scored.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return b.item.incidentDate.compareTo(a.item.incidentDate);
    });

    return scored.map((entry) => entry.item).toList();
  }

  static Set<String> _extractKeywords(String text) {
    const stopWords = <String>{
      'the', 'and', 'for', 'with', 'that', 'this', 'from', 'near',
      'was', 'were', 'are', 'have', 'has', 'had', 'not', 'but',
      'lost', 'found', 'item', 'block', 'room', 'floor',
    };
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.length >= 3 && !stopWords.contains(word))
        .toSet();
  }

  static Map<String, dynamic> _itemToPromptMap(LostFoundItem item) {
    return <String, dynamic>{
      'id': item.id,
      'type': item.type,
      'title': _cleanBoundedText(item.title, maxLength: 100),
      'description': _cleanBoundedText(item.description, maxLength: 300),
      'category': item.category,
      'campusLocation': item.campusLocation,
      'status': item.status,
      'incidentDay':
          '${item.incidentDate.year}-${item.incidentDate.month.toString().padLeft(2, '0')}-${item.incidentDate.day.toString().padLeft(2, '0')}',
    };
  }
}