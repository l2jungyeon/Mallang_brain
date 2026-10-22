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

class ApiProgramRepository implements ProgramRepository {
  ApiProgramRepository(this.client);
  final ApiClient client;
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
