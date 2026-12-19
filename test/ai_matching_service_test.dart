import 'dart:convert';

import 'package:campusfind/models/lost_found_item.dart';
import 'package:campusfind/services/ai_matching_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final targetLostItem = LostFoundItem(
    id: 'lost_1',
    type: LostFoundItem.typeLost,
    title: 'Silver Casio Calculator',
    description: 'Left in C-Block room 204 after class.',
    category: 'Electronics',
    campusLocation: 'C-Block',
    incidentDate: DateTime(2026, 12, 10, 11, 30),
    status: LostFoundItem.statusOpen,
    postedByUid: 'u1',
    postedByName: 'Ayesha',
    postedByEmail: '231001@students.au.edu.pk',
  );

  final candidateFoundItem = LostFoundItem(
    id: 'found_1',
    type: LostFoundItem.typeFound,
    title: 'Casio Scientific Calculator',
    description: 'Found on a desk in C-Block.',
    category: 'Electronics',
    campusLocation: 'C-Block',
    incidentDate: DateTime(2026, 12, 10, 12, 0),
    status: LostFoundItem.statusOpen,
    postedByUid: 'u2',
    postedByName: 'Usman',
    postedByEmail: '231002@students.au.edu.pk',
  );

  final sameTypeLostItem = targetLostItem.copyWith(id: 'lost_2');

  group('AiMatchingService (pure Gemini JSON parsing & errors)', () {
    test('suggestItemDraft parses valid Gemini JSON and validates category/location', () async {
      final service = AiMatchingService(
        generateText: (_) async => '''
```json
{
  "suggestedCategory": "electronics",
  "suggestedLocation": "library",
  "cleanedTitle": "Black HP Laptop Charger",
  "improvedDescription": "Lost a 65W black HP USB-C charger in the Library reading hall."
}
```
''',
      );

      final draft = await service.suggestItemDraft(
        rawText: 'lost black hp charger in library',
      );

      expect(draft.suggestedCategory, 'Electronics');
      expect(draft.suggestedLocation, 'Library');
      expect(draft.cleanedTitle, 'Black HP Laptop Charger');
      expect(
        draft.improvedDescription,
        'Lost a 65W black HP USB-C charger in the Library reading hall.',
      );
    });

    test('suggestItemDraft normalizes unknown category/location to defaults', () async {
      final service = AiMatchingService(
        generateText: (_) async => jsonEncode(<String, dynamic>{
          'suggestedCategory': 'Unknown Category',
          'suggestedLocation': 'Mars',
          'cleanedTitle': 'Blue Umbrella',
          'improvedDescription': 'Blue folding umbrella.',
        }),
      );

      final draft = await service.suggestItemDraft(rawText: 'blue umbrella');

      expect(draft.suggestedCategory, 'Other');
      expect(draft.suggestedLocation, 'Outside of University');
    });

    test('suggestItemDraft throws AiServiceException on empty note, invalid JSON, or API failure', () async {
      final emptyService = AiMatchingService(generateText: (_) async => '{}');
      await expectLater(
        () => emptyService.suggestItemDraft(rawText: '   '),
        throwsA(isA<AiServiceException>()),
      );

      final badJsonService = AiMatchingService(
        generateText: (_) async => 'not valid json',
      );
      await expectLater(
        () => badJsonService.suggestItemDraft(rawText: 'lost keys'),
        throwsA(isA<AiServiceException>()),
      );

      final failingService = AiMatchingService(
        generateText: (_) async => throw Exception('Network error'),
      );
      await expectLater(
        () => failingService.suggestItemDraft(rawText: 'lost keys'),
        throwsA(isA<AiServiceException>()),
      );
    });

    test('findPotentialMatches parses ranked matches and filters opposite type', () async {
      final service = AiMatchingService(
        generateText: (_) async => jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'itemId': 'found_1',
            'confidenceScore': 92,
            'reason': 'Both describe a Casio calculator at C-Block.',
          },
          <String, dynamic>{
            'itemId': 'lost_2',
            'confidenceScore': 80,
            'reason': 'Same type should be ignored.',
          },
        ]),
      );

      final matches = await service.findPotentialMatches(
        targetItem: targetLostItem,
        candidates: <LostFoundItem>[candidateFoundItem, sameTypeLostItem],
      );

      expect(matches, hasLength(1));
      expect(matches.first.itemId, 'found_1');
      expect(matches.first.confidenceScore, 92);
      expect(matches.first.item, candidateFoundItem);
    });

    test('findPotentialMatches returns empty list when no opposite-type candidates exist', () async {
      var called = false;
      final service = AiMatchingService(
        generateText: (_) async {
          called = true;
          return '[]';
        },
      );

      final matches = await service.findPotentialMatches(
        targetItem: targetLostItem,
        candidates: <LostFoundItem>[sameTypeLostItem],
      );

      expect(matches, isEmpty);
      expect(called, isFalse);
    });

    test('findPotentialMatches prioritizes relevant older same-category items over 25 newer unrelated items and excludes resolved/archived', () async {
      final unrelatedNewerItems = List<LostFoundItem>.generate(
        26,
        (i) => LostFoundItem(
          id: 'unrelated_$i',
          type: LostFoundItem.typeFound,
          title: 'Random Bottle $i',
          description: 'Water bottle left outside sports complex.',
          category: 'Other',
          campusLocation: 'Main Sports Complex',
          incidentDate: DateTime(2026, 12, 18),
          status: LostFoundItem.statusOpen,
          postedByUid: 'u$i',
          postedByName: 'Student $i',
          postedByEmail: 's$i@students.au.edu.pk',
        ),
      );

      final olderRelevant = candidateFoundItem.copyWith(
        id: 'found_old_relevant',
        incidentDate: DateTime(2026, 11, 20),
      );
      final resolvedRelevant = candidateFoundItem.copyWith(
        id: 'found_resolved',
        status: LostFoundItem.statusResolved,
      );
      final archivedRelevant = candidateFoundItem.copyWith(
        id: 'found_archived',
        status: LostFoundItem.statusArchived,
      );

      String? capturedPrompt;
      final service = AiMatchingService(
        generateText: (prompt) async {
          capturedPrompt = prompt;
          return jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'itemId': 'found_old_relevant',
              'confidenceScore': 88,
              'reason': 'Matches Casio calculator in C-Block.',
            },
          ]);
        },
      );

      final matches = await service.findPotentialMatches(
        targetItem: targetLostItem,
        candidates: <LostFoundItem>[
          ...unrelatedNewerItems,
          resolvedRelevant,
          archivedRelevant,
          olderRelevant,
        ],
      );

      expect(capturedPrompt, contains('found_old_relevant'));
      expect(capturedPrompt, isNot(contains('found_resolved')));
      expect(capturedPrompt, isNot(contains('found_archived')));
      expect(matches, hasLength(1));
      expect(matches.first.itemId, 'found_old_relevant');
    });

    test('findPotentialMatches throws AiServiceException on malformed JSON or API error', () async {
      final badService = AiMatchingService(
        generateText: (_) async => '{"unexpected": true}',
      );
      await expectLater(
        () => badService.findPotentialMatches(
          targetItem: targetLostItem,
          candidates: <LostFoundItem>[candidateFoundItem],
        ),
        throwsA(isA<AiServiceException>()),
      );

      final errorService = AiMatchingService(
        generateText: (_) async => throw Exception('Quota exceeded'),
      );
      await expectLater(
        () => errorService.findPotentialMatches(
          targetItem: targetLostItem,
          candidates: <LostFoundItem>[candidateFoundItem],
        ),
        throwsA(isA<AiServiceException>()),
      );
    });
  });
}
