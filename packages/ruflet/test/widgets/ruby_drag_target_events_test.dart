import 'package:flutter_test/flutter_test.dart';

import '../support/control_harness.dart';

// ruflet-coverage: DragTarget
//
// Every DragTarget event sends a map, so Ruby's DragTargetEvent.from_data
// (which reads a Hash) gets event.src_id. on_leave sent a Dart Set literal,
// {"src_id", id}, which went over the wire as the list ["src_id", id]
// (ruflet-engine#127).

Map<String, dynamic> _wire() => {
      '_c': 'Row',
      '_i': 1,
      'controls': [
        {
          '_c': 'Draggable',
          '_i': 10,
          'group': 'g',
          'content': {
            '_c': 'Container',
            '_i': 11,
            'width': 80,
            'height': 80,
            'content': {'_c': 'Text', '_i': 12, 'value': 'Drag me'},
          },
        },
        {'_c': 'Container', '_i': 2, 'width': 100, 'height': 80},
        {
          '_c': 'DragTarget',
          '_i': 20,
          'group': 'g',
          'on_will_accept': true,
          'on_accept': true,
          'on_leave': true,
          'content': {
            '_c': 'Container',
            '_i': 21,
            'width': 120,
            'height': 80,
            'content': {'_c': 'Text', '_i': 22, 'value': 'Drop here'},
          },
        },
      ],
    };

void main() {
  for (final design in HarnessDesign.values) {
    testWidgets('${design.name} DragTarget on_leave sends a map with src_id',
        (tester) async {
      final mount = await mountWire(tester, design, _wire());

      final start = tester.getCenter(find.text('Drag me'));
      final gesture = await tester.startGesture(start);
      await tester.pump();
      // Over the target, then back off it before letting go.
      await gesture.moveTo(tester.getCenter(find.text('Drop here')));
      await tester.pump();
      await gesture.moveTo(start);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final events = [
        for (final message in mount.backend.sent)
          if (message.id == 20) message
      ];
      expect([for (final e in events) e.name], ['will_accept', 'leave']);
      final leave = events.last.data;
      expect(leave, isA<Map>());
      expect(leave, {'src_id': 10});
    });

    testWidgets('${design.name} DragTarget accept still sends src_id, x and y',
        (tester) async {
      final mount = await mountWire(tester, design, _wire());

      final start = tester.getCenter(find.text('Drag me'));
      final gesture = await tester.startGesture(start);
      await tester.pump();
      await gesture.moveTo(tester.getCenter(find.text('Drop here')));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final events = [
        for (final message in mount.backend.sent)
          if (message.id == 20) message
      ];
      expect([for (final e in events) e.name], ['will_accept', 'accept']);
      expect(events.first.data, {'accept': true, 'src_id': 10});
      final accept = events.last.data as Map;
      expect(accept['src_id'], 10);
      expect(accept.keys, containsAll(<String>['src_id', 'x', 'y']));
    });
  }
}
