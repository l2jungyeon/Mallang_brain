import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/app_config.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    runApp(
      MallangApp(
        config: AppConfig.fromEnvironment(),
        splashDuration: const Duration(milliseconds: 1600),
      ),
    );
  } on FormatException catch (error) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('앱 연결 설정을 확인해주세요. ${error.message}'),
            ),
          ),
        ),
      ),
    );
  }
}
