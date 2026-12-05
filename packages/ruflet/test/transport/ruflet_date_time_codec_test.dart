import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:msgpack_dart/msgpack_dart.dart' as msgpack;
import 'package:ruflet/ruflet.dart';
import 'package:ruflet/src/transport/ruflet_msgpack_decoder.dart';

// Ruflet::Protocol.date_time sends a Ruby Time's to_s as MessagePack
// extension 1. A UTC Time is written "2024-05-01 10:00:00 UTC" (CRuby and
// mruby), which DateTime.parse rejects, so a message carrying
// date_picker(value: Time.now.utc) failed to decode (ruflet-engine#123).

DateTime _decodeExt1(String text) => RufletMsgpackDecoder()
    .decodeObject(1, Uint8List.fromList(utf8.encode(text))) as DateTime;

/// {"value" => <ext 1 "text">}, as ruflet_server's WireCodec packs it.
Uint8List _messageWithDate(String text) {
  final data = utf8.encode(text);
  return Uint8List.fromList([
    0x81, // fixmap, 1 entry
    0xa5, ...utf8.encode('value'), // fixstr "value"
    0xc7, data.length, 0x01, ...data, // ext 8, type 1
  ]);
}

void main() {
  group('extension 1 (Ruflet::Protocol.date_time)', () {
    test('a UTC Ruby Time decodes as that UTC instant', () {
      final value = _decodeExt1('2024-05-01 10:00:00 UTC');
      expect(value, DateTime.utc(2024, 5, 1, 10));
      expect(value.isUtc, isTrue);
    });

    test('a Ruby Time with an offset decodes as before', () {
      expect(_decodeExt1('2024-05-01 10:00:00 -0500'),
          DateTime.utc(2024, 5, 1, 15));
      expect(_decodeExt1('2024-05-01 10:00:00 +0000'),
          DateTime.utc(2024, 5, 1, 10));
    });

    test('ISO-8601 and date-only strings decode as before', () {
      expect(_decodeExt1('2024-05-01T10:00:00Z'), DateTime.utc(2024, 5, 1, 10));
      expect(_decodeExt1('2024-05-01T10:00:00+02:00'),
          DateTime.utc(2024, 5, 1, 8));
      final dateOnly = _decodeExt1('2024-05-01');
      expect(dateOnly, DateTime(2024, 5, 1));
      expect(dateOnly.isUtc, isFalse);
    });

    test('a value that is not a date still fails', () {
      expect(() => _decodeExt1('not a date'), throwsFormatException);
      expect(() => _decodeExt1('UTC'), throwsFormatException);
    });

    test('a whole message with a UTC date decodes', () {
      final decoded = msgpack.deserialize(
          _messageWithDate('2024-05-01 10:00:00 UTC'),
          extDecoder: RufletMsgpackDecoder()) as Map;
      expect(decoded['value'], DateTime.utc(2024, 5, 1, 10));
    });
  });

  group('Control.getDateTime with a string prop', () {
    final backend = RufletBackend(
        pageUri: Uri.parse('uri'),
        assetsDir: '',
        extensions: [],
        multiView: false);

    Control picker(Object? value) => Control(
        id: 1,
        type: 'DatePicker',
        properties: {'value': value},
        backend: backend);

    test('reads a UTC Ruby Time string', () {
      expect(picker('2024-05-01 10:00:00 UTC').getDateTime('value'),
          DateTime.utc(2024, 5, 1, 10).toLocal());
    });

    test('reads offsets, ISO-8601 and date-only strings as before', () {
      expect(picker('2024-05-01 10:00:00 -0500').getDateTime('value'),
          DateTime.utc(2024, 5, 1, 15).toLocal());
      expect(picker('2024-05-01T10:00:00Z').getDateTime('value'),
          DateTime.utc(2024, 5, 1, 10).toLocal());
      expect(picker('2024-05-01').getDateTime('value'), DateTime(2024, 5, 1));
    });

    test('parseRubyDateTime reads the " UTC" suffix as Z', () {
      expect(parseRubyDateTime('2024-05-01 10:00:00 UTC'),
          DateTime.utc(2024, 5, 1, 10));
    });
  });
}
