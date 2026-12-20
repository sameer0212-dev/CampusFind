// Standalone cleanup + seed script for CampusFind real demo items.
// NOT wired into lib/main.dart.
//
// Usage:
//   dart run scripts/seed_real_demo_items.dart --dry-run
//   dart run scripts/seed_real_demo_items.dart --confirm-delete --token=<OAUTH_ACCESS_TOKEN>
//
// Tip: Obtain an OAuth access token via `gcloud auth print-access-token` or
// pass `--dry-run` to preview all payloads and print the cheat sheet.

import 'dart:convert';
import 'dart:io';

const String defaultProjectId = 'campusfindapp-c3d0c';

class SeedItem {
  const SeedItem({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.category,
    required this.campusLocation,
    required this.status,
    required this.postedByUid,
    required this.postedByName,
    required this.postedByEmail,
    required this.isPriority,
    required this.posterPoints,
    required this.question,
    required this.expectedAnswer,
    required this.hoursAgo,
  });

  final String id;
  final String type;
  final String title;
  final String description;
  final String category;
  final String campusLocation;
  final String status;
  final String postedByUid;
  final String postedByName;
  final String postedByEmail;
  final bool isPriority;
  final int posterPoints;
  final String question;
  final String expectedAnswer;
  final int hoursAgo;
}

const String studentUid = 'demo-student-2501388';
const String studentName = '2501388';
const String studentEmail = '2501388@students.au.edu.pk';

const String facultyUid = 'demo-faculty-muaikashijin';
const String facultyName = 'Dr. Kashif (Faculty)';
const String facultyEmail = 'muaikashijin@gmail.com';

const List<SeedItem> seedItems = <SeedItem>[
  SeedItem(
    id: 'demo_charger_01',
    type: 'found',
    title: 'Type-C wall charger',
    description:
        'Found a Type-C wall charger with an attached cable near the power outlet in C-Block.',
    category: 'Electronics',
    campusLocation: 'C-Block',
    status: 'open',
    postedByUid: studentUid,
    postedByName: studentName,
    postedByEmail: studentEmail,
    isPriority: false,
    posterPoints: 60,
    question: 'What wattage/brand is the charger and what cable is attached?',
    expectedAnswer: 'UGREEN 30W with Ronin cable',
    hoursAgo: 2,
  ),
  SeedItem(
    id: 'demo_laptop_02',
    type: 'lost',
    title: 'Laptop',
    description:
        'Misplaced my laptop in a lecture hall after the afternoon session. Please contact if found.',
    category: 'Electronics',
    campusLocation: 'Lecture Hall',
    status: 'open',
    postedByUid: facultyUid,
    postedByName: facultyName,
    postedByEmail: facultyEmail,
    isPriority: true,
    posterPoints: 20,
    question: 'What model/color is it and are there any stickers on it?',
    expectedAnswer: 'Silver HP ProBook with cat stickers',
    hoursAgo: 4,
  ),
  SeedItem(
    id: 'demo_bottle_03',
    type: 'found',
    title: 'Steel water bottle',
    description:
        'Found an insulated steel water bottle left on a table at Upper Cafe.',
    category: 'Other',
    campusLocation: 'Upper Cafe',
    status: 'open',
    postedByUid: studentUid,
    postedByName: studentName,
    postedByEmail: studentEmail,
    isPriority: false,
    posterPoints: 60,
    question: 'What color/finish is the bottle?',
    expectedAnswer: 'White painted steel',
    hoursAgo: 6,
  ),
  SeedItem(
    id: 'demo_jacket_04',
    type: 'found',
    title: 'Jacket',
    description:
        'Found a jacket left on a bench in the sitting area outside A-Block.',
    category: 'Accessories',
    campusLocation: 'Sitting Area Outside A-Block',
    status: 'claimed',
    postedByUid: facultyUid,
    postedByName: facultyName,
    postedByEmail: facultyEmail,
    isPriority: false,
    posterPoints: 20,
    question: 'What color/brand is it and is there text on the back?',
    expectedAnswer: 'Red/burgundy Ideas jacket with printed text on the back',
    hoursAgo: 10,
  ),
  SeedItem(
    id: 'demo_phone_05',
    type: 'found',
    title: 'Android smartphone',
    description:
        'Found an Android smartphone in the Library silent study area. Screen is locked.',
    category: 'Electronics',
    campusLocation: 'Library',
    status: 'open',
    postedByUid: studentUid,
    postedByName: studentName,
    postedByEmail: studentEmail,
    isPriority: false,
    posterPoints: 60,
    question: 'What model is it and what is on the lockscreen?',
    expectedAnswer:
        'Samsung A32 with a black-and-white anime lockscreen wallpaper',
    hoursAgo: 14,
  ),
  SeedItem(
    id: 'demo_headphones_06',
    type: 'lost',
    title: 'Over-ear headphones',
    description:
        'Lost my wireless over-ear headphones somewhere near the Main Sports Complex.',
    category: 'Electronics',
    campusLocation: 'Main Sports Complex',
    status: 'open',
    postedByUid: studentUid,
    postedByName: studentName,
    postedByEmail: studentEmail,
    isPriority: false,
    posterPoints: 60,
    question: 'What brand, model, and color are they?',
    expectedAnswer: 'Black Sony WH-CH520',
    hoursAgo: 18,
  ),
  SeedItem(
    id: 'demo_register_07',
    type: 'found',
    title: 'Notebook / register',
    description:
        'Found a spiral-bound course register left behind in NCSA-Block.',
    category: 'Books & Stationery',
    campusLocation: 'NCSA-Block',
    status: 'resolved',
    postedByUid: facultyUid,
    postedByName: facultyName,
    postedByEmail: facultyEmail,
    isPriority: false,
    posterPoints: 20,
    question: 'What color is the register?',
    expectedAnswer: 'Blue',
    hoursAgo: 30,
  ),
  SeedItem(
    id: 'demo_cnic_08',
    type: 'found',
    title: 'ID card / CNIC',
    description:
        'Found a national ID card near the Gate Area. Details hidden for owner privacy.',
    category: 'ID Cards & Documents',
    campusLocation: 'Gate Area',
    status: 'open',
    postedByUid: studentUid,
    postedByName: studentName,
    postedByEmail: studentEmail,
    isPriority: false,
    posterPoints: 60,
    question: 'Whose name is on the card?',
    expectedAnswer: 'Rohan Ali',
    hoursAgo: 1,
  ),
];

Future<void> main(List<String> args) async {
  final dryRun = args.contains('--dry-run');
  final confirmDelete = args.contains('--confirm-delete');
  final projectId = _readArg(args, '--project') ?? defaultProjectId;
  var token = _readArg(args, '--token') ?? Platform.environment['FIREBASE_TOKEN'];

  stdout.writeln('CampusFind Demo Cleanup + Seed Script');
  stdout.writeln('Project: $projectId | Mode: ${dryRun ? 'DRY-RUN' : 'LIVE'}');

  _printCheatSheet();

  if (dryRun) {
    stdout.writeln('\n[DRY-RUN] Previewing ${seedItems.length} items and 2 sample claims.');
    for (final item in seedItems) {
      stdout.writeln(' - ${item.id}: [${item.type}/${item.status}] ${item.title} '
          '(isPriority=${item.isPriority}, posterPoints=${item.posterPoints})');
    }
    return;
  }

  if (!confirmDelete) {
    stdout.write(
      '\nWARNING: This will delete existing documents in `items`, `claims`, '
      'and `handover_codes`.\nType DELETE to continue: ',
    );
    final input = stdin.readLineSync()?.trim();
    if (input != 'DELETE') {
      stdout.writeln('Aborted.');
      exit(1);
    }
  }

  if (token == null || token.isEmpty) {
    token = await _tryGcloudToken();
  }
  if (token == null || token.isEmpty) {
    stderr.writeln(
      'Missing OAuth access token. Pass --token=<TOKEN> or run with --dry-run.',
    );
    exit(2);
  }

  final client = HttpClient();
  try {
    final baseUrl =
        'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents';

    for (final collection in <String>['handover_codes', 'claims', 'items']) {
      await _deleteCollection(client, baseUrl, token, collection);
    }

    final now = DateTime.now().toUtc();
    for (final item in seedItems) {
      final createdAt = now.subtract(Duration(hours: item.hoursAgo));
      final itemFields = <String, dynamic>{
        'id': _strVal(item.id),
        'type': _strVal(item.type),
        'title': _strVal(item.title),
        'description': _strVal(item.description),
        'category': _strVal(item.category),
        'campusLocation': _strVal(item.campusLocation),
        'incidentDate': _tsVal(createdAt),
        'createdAt': _tsVal(createdAt),
        'updatedAt': _tsVal(createdAt),
        'imageUrl': _nullVal(),
        'status': _strVal(item.status),
        'postedByUid': _strVal(item.postedByUid),
        'postedByName': _strVal(item.postedByName),
        'postedByEmail': _strVal(item.postedByEmail),
        'hasVerificationQuestion': _boolVal(true),
        'isPhotoSensitive': _boolVal(item.id == 'demo_cnic_08'),
        'isPriority': _boolVal(item.isPriority),
        'posterPoints': _intVal(item.posterPoints),
        'activeClaimCount': _intVal(item.id == 'demo_jacket_04' ? 1 : 0),
        'approvedClaimCount': _intVal(item.id == 'demo_register_07' ? 1 : 0),
        'approvedUnconfirmedCount': _intVal(0),
      };
      await _upsertDoc(client, '$baseUrl/items/${item.id}', token, itemFields);
      await _upsertDoc(
        client,
        '$baseUrl/items/${item.id}/private/question',
        token,
        <String, dynamic>{
          'question': _strVal(item.question),
          'updatedAt': _tsVal(createdAt),
        },
      );
      await _upsertDoc(
        client,
        '$baseUrl/items/${item.id}/private/answer',
        token,
        <String, dynamic>{
          'answer': _strVal(item.expectedAnswer),
          'updatedAt': _tsVal(createdAt),
        },
      );
    }

    // Seed 1 pending claim on demo_jacket_04 and 1 resolved/confirmed claim on demo_register_07
    final pendingClaimId = 'demo_jacket_04_$studentUid';
    await _upsertDoc(
      client,
      '$baseUrl/claims/$pendingClaimId',
      token,
      <String, dynamic>{
        'id': _strVal(pendingClaimId),
        'itemId': _strVal('demo_jacket_04'),
        'itemTitle': _strVal('Jacket'),
        'itemType': _strVal('found'),
        'posterUid': _strVal(facultyUid),
        'claimantUid': _strVal(studentUid),
        'claimantName': _strVal(studentName),
        'claimantEmail': _strVal(studentEmail),
        'verificationDetails': _strVal(
          'Left my Ideas jacket near A-Block sitting area around noon.',
        ),
        'verificationAnswer': _strVal(
          'Red/burgundy Ideas jacket with printed text on the back',
        ),
        'status': _strVal('pending'),
        'handoverConfirmed': _boolVal(false),
        'createdAt': _tsVal(now.subtract(const Duration(hours: 2))),
        'updatedAt': _tsVal(now.subtract(const Duration(hours: 2))),
      },
    );

    final resolvedClaimId = 'demo_register_07_$studentUid';
    await _upsertDoc(
      client,
      '$baseUrl/claims/$resolvedClaimId',
      token,
      <String, dynamic>{
        'id': _strVal(resolvedClaimId),
        'itemId': _strVal('demo_register_07'),
        'itemTitle': _strVal('Notebook / register'),
        'itemType': _strVal('found'),
        'posterUid': _strVal(facultyUid),
        'claimantUid': _strVal(studentUid),
        'claimantName': _strVal(studentName),
        'claimantEmail': _strVal(studentEmail),
        'verificationDetails': _strVal(
          'Blue spiral register for Data Structures left in NCSA-Block.',
        ),
        'verificationAnswer': _strVal('Blue'),
        'status': _strVal('approved'),
        'handoverConfirmed': _boolVal(true),
        'handoverConfirmedAt': _tsVal(now.subtract(const Duration(hours: 12))),
        'enteredHandoverCode': _strVal('AU25DEMO'),
        'createdAt': _tsVal(now.subtract(const Duration(hours: 20))),
        'updatedAt': _tsVal(now.subtract(const Duration(hours: 12))),
      },
    );

    stdout.writeln('\nSeeded ${seedItems.length} items and 2 sample claims successfully.');
  } finally {
    client.close();
  }
}

void _printCheatSheet() {
  stdout.writeln('\n=== Verification Questions & Expected Answers Cheat Sheet ===');
  stdout.writeln('| ID | Public Title | Type / Status | Verification Question | Expected Answer |');
  stdout.writeln('| :--- | :--- | :--- | :--- | :--- |');
  for (final item in seedItems) {
    stdout.writeln(
      '| `${item.id}` | ${item.title} | ${item.type} / ${item.status}'
      '${item.isPriority ? ' (PRIORITY)' : ''} | ${item.question} | ${item.expectedAnswer} |',
    );
  }
}

String? _readArg(List<String> args, String prefix) {
  for (final arg in args) {
    if (arg.startsWith('$prefix=')) {
      return arg.substring(prefix.length + 1).trim();
    }
  }
  return null;
}

Future<String?> _tryGcloudToken() async {
  try {
    final res = await Process.run('gcloud', <String>[
      'auth',
      'print-access-token',
    ]);
    if (res.exitCode == 0) {
      return (res.stdout as String).trim();
    }
  } catch (_) {}
  return null;
}

Future<void> _deleteCollection(
  HttpClient client,
  String baseUrl,
  String token,
  String collection,
) async {
  final docs = await _listDocNames(client, '$baseUrl/$collection', token);
  for (final name in docs) {
    if (collection == 'items') {
      await _deleteDoc(client, 'https://firestore.googleapis.com/v1/$name/private/question', token);
      await _deleteDoc(client, 'https://firestore.googleapis.com/v1/$name/private/answer', token);
    }
    await _deleteDoc(client, 'https://firestore.googleapis.com/v1/$name', token);
  }
  stdout.writeln('Cleared ${docs.length} docs from $collection.');
}

Future<List<String>> _listDocNames(
  HttpClient client,
  String url,
  String token,
) async {
  final req = await client.getUrl(Uri.parse('$url?pageSize=200'));
  req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  final res = await req.close();
  final body = await utf8.decodeStream(res);
  if (res.statusCode != 200) return const <String>[];
  final decoded = jsonDecode(body) as Map<String, dynamic>;
  final docs = decoded['documents'] as List<dynamic>? ?? const <dynamic>[];
  return docs
      .whereType<Map<String, dynamic>>()
      .map((d) => d['name'] as String)
      .toList();
}

Future<void> _deleteDoc(HttpClient client, String url, String token) async {
  final req = await client.deleteUrl(Uri.parse(url));
  req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  final res = await req.close();
  await res.drain<void>();
}

Future<void> _upsertDoc(
  HttpClient client,
  String url,
  String token,
  Map<String, dynamic> fields,
) async {
  final req = await client.patchUrl(Uri.parse(url));
  req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  req.headers.contentType = ContentType.json;
  req.write(jsonEncode(<String, dynamic>{'fields': fields}));
  final res = await req.close();
  final body = await utf8.decodeStream(res);
  if (res.statusCode < 200 || res.statusCode >= 300) {
    throw HttpException('Firestore PATCH $url failed (${res.statusCode}): $body');
  }
}

Map<String, dynamic> _strVal(String v) => <String, dynamic>{'stringValue': v};
Map<String, dynamic> _boolVal(bool v) => <String, dynamic>{'booleanValue': v};
Map<String, dynamic> _intVal(int v) => <String, dynamic>{'integerValue': '$v'};
Map<String, dynamic> _tsVal(DateTime v) =>
    <String, dynamic>{'timestampValue': v.toUtc().toIso8601String()};
Map<String, dynamic> _nullVal() => <String, dynamic>{'nullValue': null};
