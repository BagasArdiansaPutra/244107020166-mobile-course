import 'package:flutter_test/flutter_test.dart';
import 'package:week12_pengujian_dan_jaminan_kualitas/is_valid_task_title.dart';

void main() {
  group('isValidTaskTitle', () {
    test('menerima judul berisi teks', () {
      expect(isValidTaskTitle('Belajar Flutter'), isTrue);
    });

    test('menolak teks kosong atau hanya spasi', () {
      expect(isValidTaskTitle(''), isFalse);
      expect(isValidTaskTitle('   '), isFalse);
    });
  });
}
