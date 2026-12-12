import 'package:pomodoro_app/presentation/tag/tag_config_editor_state.dart';
import 'package:test/test.dart';

void main() {
  group('TagConfigEditorState', () {
    test('updateInput trims tag name', () {
      final editor = TagConfigEditorState()..tagName = '  Focus  ';
      final input = editor.updateInput('tag-1');
      expect(input.name, 'Focus');
    });

    test('updateInput uses snapped config values from editor fields', () {
      final editor = TagConfigEditorState()
        ..tagName = 'Work'
        ..focusMin = 30;
      final input = editor.updateInput('tag-1');
      expect(input.pomodoro.focusDurationSec, 30 * 60);
    });
  });
}