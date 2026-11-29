import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/app_settings.dart';

void main() {
  test('streamQualityLabel names the three tiers, falls back raw', () {
    expect(AppSettings.streamQualityLabel(480), '流畅（480）');
    expect(AppSettings.streamQualityLabel(540), '标准（540）');
    expect(AppSettings.streamQualityLabel(720), '清晰（720）');
    expect(AppSettings.streamQualityLabel(999), '999');
  });
}
