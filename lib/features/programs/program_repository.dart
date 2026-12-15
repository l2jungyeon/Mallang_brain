import 'dart:convert';

import 'package:flutter/services.dart';

import '../../core/api_client.dart';
import '../screening/domain/models.dart';

class ProgramSummary {
  const ProgramSummary({
    required this.id,
    required this.title,
    required this.domains,
    required this.instructions,
    required this.difficulty,
    required this.version,
    required this.locale,
    required this.reason,
  });
  final String id, title, instructions, difficulty, version, locale, reason;
  final List<String> domains;
  factory ProgramSummary.fromJson(Map<String, dynamic> json) {
    final domains = (json['domain_ids'] as List).cast<String>();
    if (domains.any((id) => !domainIds.contains(id))) {
      throw const FormatException('Unsupported program domain');
    }
    return ProgramSummary(
      id: json['id'] as String,
      title: json['title'] as String,
      domains: List.unmodifiable(domains),
      instructions: json['instructions'] as String,
      difficulty: json['difficulty'] as String,
      version: json['version'] as String,
      locale: json['locale'] as String,
      reason: json['recommendation_reason'] as String,
    );
  }
}

abstract class ProgramRepository {
  Future<List<ProgramSummary>> load();
  Future<ProgramSummary> getById(String id);
}

class MockProgramRepository implements ProgramRepository {
  MockProgramRepository(this.bundle);
  final AssetBundle bundle;
  @override
  Future<List<ProgramSummary>> load() async {
    final json = jsonDecode(
      await bundle.loadString('assets/mock/programs.json'),
    ) as List;
    return json
        .map((row) => ProgramSummary.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ProgramSummary> getById(String id) async =>
      (await load()).firstWhere((row) => row.id == id);
}

/// 인지 건강 프로그램 한 회차의 짧은 결과 설명을 써 주는 곳(서버 LLM).
/// 보내는 것은 활동 이름·영역·푼 수·맞힌 수·난이도(하·중·상)뿐이다(2026-11-30).
abstract interface class ProgramSummaryWriter {
  /// 실패하면 null(화면은 앱이 정한 문장을 쓴다).
  Future<String?> summarizeRound(List<Map<String, Object>> activities);
}

class ApiProgramRepository implements ProgramRepository, ProgramSummaryWriter {
  ApiProgramRepository(this.client);
  final ApiClient client;

  @override
  Future<String?> summarizeRound(List<Map<String, Object>> activities) async {
    try {
      // 서버는 LLM 을 최대 두 번 부른다(한 번 2~3초, 제한 12초). 기본 10초로는
      // 두 번째 시도 중에 끊길 수 있어 30초까지 기다린다.
      final data = await client.post(
        'program-summaries',
        data: {'activities': activities},
        receiveTimeout: const Duration(seconds: 30),
      );
      final text = (data as Map)['text'];
      return text is String && text.trim().isNotEmpty ? text.trim() : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<ProgramSummary>> load() async {
    final data = await client.get('programs');
    try {
      return (data as List)
          .map(
            (row) =>
                ProgramSummary.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList();
    } catch (_) {
      throw const ApiFailure('INVALID_PROGRAM_RESPONSE');
    }
  }

  @override
  Future<ProgramSummary> getById(String id) async {
    if (!RegExp(r'^[a-zA-Z0-9_.:-]+$').hasMatch(id)) {
      throw const ApiFailure('INVALID_PROGRAM_ID');
    }
    final data = await client.get('programs/$id');
    try {
      return ProgramSummary.fromJson(Map<String, dynamic>.from(data as Map));
    } catch (_) {
      throw const ApiFailure('INVALID_PROGRAM_RESPONSE');
    }
  }
}
