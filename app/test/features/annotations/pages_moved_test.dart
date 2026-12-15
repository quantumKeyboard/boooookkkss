import 'package:boooookkkss/features/annotations/selection_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Rebuilds on every tick, like the selection handles.
class _Follower extends StatefulWidget {
  const _Follower(this.moved);

  final PagesMoved moved;

  @override
  State<_Follower> createState() => _FollowerState();
}

class _FollowerState extends State<_Follower> {
  @override
  void initState() {
    super.initState();
    widget.moved.addListener(_tick);
  }

  @override
  void dispose() {
    widget.moved.removeListener(_tick);
    super.dispose();
  }

  void _tick() => setState(() {});

  @override
  Widget build(BuildContext context) =>
      Text('${widget.moved.value}', textDirection: TextDirection.ltr);
}

void main() {
  testWidgets('a tick during layout reaches listeners after the frame, '
      'without "Build scheduled during frame"', (tester) async {
    final moved = PagesMoved();
    addTearDown(moved.dispose);
    var tickInLayout = false;
    late StateSetter relayout;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            _Follower(moved),
            StatefulBuilder(
              builder: (context, setState) {
                relayout = setState;
                return LayoutBuilder(
                  builder: (context, constraints) {
                    // A scroll view correcting its position during layout.
                    if (tickInLayout) moved.tick();
                    return const SizedBox(height: 10);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
    tickInLayout = true;
    relayout(() {});
    await tester.pump();
    expect(tester.takeException(), isNull);
    tickInLayout = false;
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('a tick outside a frame is delivered at once', (tester) async {
    final moved = PagesMoved();
    addTearDown(moved.dispose);
    await tester.pumpWidget(_Follower(moved));
    moved.tick();
    expect(moved.value, 1);
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}
