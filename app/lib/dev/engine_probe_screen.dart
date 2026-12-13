/// Dev-only (T106 tracer bullet) screen: pick a fixture, see its page 1. Temporary and unstyled.
library;

import 'package:material_ui/material_ui.dart';

import 'engine_probe.dart';

/// Route name of the probe; registered in debug and profile builds only.
const engineProbeRoute = '/dev/engine-probe';

/// Builds the probe for [engineProbeRoute]. An [EngineProbeController] passed as the route's
/// arguments is used (and left for its owner to shut down); otherwise the screen makes its own.
Widget buildEngineProbeRoute(BuildContext context) {
  final controller = ModalRoute.of(context)?.settings.arguments;
  return _FixtureLoader(
    controller: controller is EngineProbeController ? controller : null,
  );
}

class _FixtureLoader extends StatefulWidget {
  const _FixtureLoader({this.controller});

  final EngineProbeController? controller;

  @override
  State<_FixtureLoader> createState() => _FixtureLoaderState();
}

class _FixtureLoaderState extends State<_FixtureLoader> {
  final _fixtures = locateProbeFixtures();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: _fixtures,
    builder: (context, snapshot) => snapshot.hasError
        ? Scaffold(body: Center(child: Text('${snapshot.error}')))
        : EngineProbeScreen(
            fixturePaths: snapshot.data ?? const [],
            controller: widget.controller,
          ),
  );
}

/// Lists [fixturePaths]; tapping one opens it and shows page 1 as tiles.
class EngineProbeScreen extends StatefulWidget {
  const EngineProbeScreen({
    super.key,
    required this.fixturePaths,
    this.controller,
  });

  /// The rendered page (present only while a page is shown).
  static const pageKey = ValueKey('engine-probe-page');

  /// The error text (present only after a failure).
  static const errorKey = ValueKey('engine-probe-error');

  final List<String> fixturePaths;

  /// Supplied controllers are not shut down by the screen.
  final EngineProbeController? controller;

  @override
  State<EngineProbeScreen> createState() => _EngineProbeScreenState();
}

class _EngineProbeScreenState extends State<EngineProbeScreen> {
  late EngineProbeController _controller;
  late bool _owned;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(EngineProbeScreen old) {
    super.didUpdateWidget(old);
    if (widget.controller != old.controller) {
      _release();
      _attach();
    }
  }

  void _attach() {
    _owned = widget.controller == null;
    _controller = widget.controller ?? EngineProbeController();
    _controller.addListener(_changed);
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  void _release() {
    _controller.removeListener(_changed);
    if (_owned) _controller.shutdown();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    return Scaffold(
      appBar: AppBar(title: const Text('Engine probe')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            children: [
              for (final path in widget.fixturePaths)
                TextButton(
                  onPressed: () => _controller.show(path),
                  child: Text(_fileName(path)),
                ),
            ],
          ),
          Expanded(child: Center(child: _body(state))),
        ],
      ),
    );
  }

  Widget _body(ProbeState state) => switch (state) {
    ProbeIdle() => const Text('Pick a fixture'),
    ProbeLoading() => const CircularProgressIndicator(),
    ProbeFailed(:final message) => Text(
      message,
      key: EngineProbeScreen.errorKey,
    ),
    ProbeShown(:final page) => Column(
      children: [
        Text('page 1 of ${page.pageCount}'),
        Expanded(child: FittedBox(child: _PageView(page))),
      ],
    ),
  };
}

String _fileName(String path) => path.split(RegExp(r'[\\/]')).last;

/// The tiles of [page] at one logical pixel per device pixel (the parent scales it to fit).
class _PageView extends StatelessWidget {
  const _PageView(this.page);

  final ProbedPage page;

  @override
  Widget build(BuildContext context) {
    final size = page.sizePx;
    return SizedBox(
      key: EngineProbeScreen.pageKey,
      width: size.width,
      height: size.height,
      child: Stack(
        children: [
          for (final tile in page.tiles)
            Positioned(
              left: tile.x.toDouble(),
              top: tile.y.toDouble(),
              width: tile.image.width.toDouble(),
              height: tile.image.height.toDouble(),
              child: RawImage(image: tile.image),
            ),
        ],
      ),
    );
  }
}
