import 'dart:convert';

import 'package:flutter/services.dart';

abstract class ProgramRepository {
  Future<List<Map<String, dynamic>>> load();
}

class MockProgramRepository implements ProgramRepository {
  MockProgramRepository(this.bundle);
  final AssetBundle bundle;
  @override
  Future<List<Map<String, dynamic>>> load() async {
    final json = jsonDecode(
      await bundle.loadString('assets/mock/programs.json'),
    ) as List;
    return json.cast<Map<String, dynamic>>();
  }
}
