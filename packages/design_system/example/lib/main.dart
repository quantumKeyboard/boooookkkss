import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart' show makeTestCover;
import 'package:material_ui/material_ui.dart';

/// Every design_system component, in the states it has. Hover, press and keyboard focus are live:
/// try them. Colours and type here come only from the design system.
void main() => runApp(const GalleryApp());

class GalleryApp extends StatelessWidget {
  const GalleryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'boooookkkss design gallery',
      debugShowCheckedModeBanner: false,
      theme: BkTheme.dark(),
      home: const GalleryPage(),
    );
  }
}

class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  MemoryImage? _cover;
  MemoryImage? _cover2;
  var _tab = 0;
  var _navIndex = 1;
  var _progress = 0.43;
  var _lifted = false;

  @override
  void initState() {
    super.initState();
    makeTestCover().then((c) {
      if (mounted) setState(() => _cover = c);
    });
    makeTestCover(
      top: const Color(0xFF2E5B8A),
      bottom: const Color(0xFF101C2B),
    ).then((c) {
      if (mounted) setState(() => _cover2 = c);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BkColors.ink,
      body: ListView(
        padding: const EdgeInsets.all(BkSpacing.desktopGutter),
        children: [
          Text(
            'DESIGN GALLERY',
            style: BkText.displayXL.copyWith(color: BkColors.textHi),
          ),
          Text(
            'Every component of packages/design_system. Pointer and keyboard states are live.',
            style: BkText.bodySmall,
          ),
          _section('Round icon button', [
            RoundIconButton(
              icon: Icons.arrow_back,
              semanticLabel: 'Back',
              onPressed: () {},
            ),
            RoundIconButton(
              icon: Icons.settings_outlined,
              semanticLabel: 'Settings',
              onPressed: () {},
            ),
            RoundIconButton(
              icon: Icons.more_horiz,
              semanticLabel: 'More',
              onPressed: null,
            ),
          ], note: 'default, default, disabled'),
          _section('Section caps', const [
            SectionCaps('Currently reading'),
            SectionCaps('Fiction', count: '42'),
          ]),
          const OrnamentDivider(icon: OrnamentIcon.spectacles),
          const OrnamentDivider(icon: OrnamentIcon.openBook),
          const OrnamentDivider(icon: OrnamentIcon.quill),
          const OrnamentDivider(icon: OrnamentIcon.bookmark),
          _section('Gradient progress bar', [
            SizedBox(
              width: 320,
              child: Column(
                children: [
                  for (final v in [0.0, 0.25, _progress, 1.0]) ...[
                    GradientProgressBar(value: v),
                    const SizedBox(height: BkSpacing.s12),
                  ],
                ],
              ),
            ),
            RoundIconButton(
              icon: Icons.add,
              semanticLabel: 'More progress',
              onPressed: () =>
                  setState(() => _progress = (_progress + 0.1) % 1),
            ),
          ], note: '0, 25 %, live (tap +), 100 %'),
          _section('Ribbon', const [
            SizedBox(
              width: 60,
              height: 90,
              child: Stack(
                children: [Positioned(top: 0, right: 10, child: Ribbon())],
              ),
            ),
          ]),
          _section(
            'Cover card',
            [
              _w(
                150,
                CoverCard(title: 'Moby-Dick', image: _cover, progress: 0.43),
              ),
              _w(150, CoverCard(title: 'Emma', image: _cover2)),
              _w(
                150,
                const CoverCard(
                  title: 'The Brothers Karamazov',
                  author: 'Fyodor Dostoevsky',
                  progress: 0.8,
                ),
              ),
              _w(
                150,
                CoverCard(
                  title: 'Press and hold me',
                  image: _cover,
                  lifted: _lifted,
                  onTap: () => setState(() => _lifted = !_lifted),
                ),
              ),
            ],
            note: 'in progress, new, no cover, tappable (tap toggles the lift)',
          ),
          _section('Stat tile', const [
            SizedBox(
              width: 180,
              child: StatTile(value: '12', label: 'Books finished'),
            ),
            SizedBox(
              width: 200,
              child: StatTile(
                value: '4.5 h',
                label: 'Read this week',
                caption: '+30 min on last week',
              ),
            ),
          ]),
          _section('Heatmap and time bars', [
            _w(
              420,
              HeatmapGrid(
                cells: [
                  for (var i = 0; i < 53 * 7; i++)
                    HeatmapCell(
                      date: DateTime.utc(2026, 1, 5).add(Duration(days: i)),
                      level: (i * 3 + i ~/ 7) % 5,
                      tooltip: 'Day $i',
                    ),
                ],
              ),
            ),
            _w(
              320,
              const TimeBars(
                rows: [
                  TimeBarRow(
                    label: 'Pride and Prejudice',
                    value: '12 h 40 m',
                    fraction: 1,
                  ),
                  TimeBarRow(label: 'Emma', value: '3 h', fraction: 0.24),
                ],
              ),
            ),
          ]),
          _section('Bar chart and segmented chips', [
            _w(
              320,
              SegmentedChips<String>(
                values: const ['Week', 'Month', 'Year'],
                selected: 'Week',
                label: (v) => v,
                onSelected: (_) {},
              ),
            ),
            _w(
              320,
              const BarChart(
                topLabel: '1 h',
                caption: 'Total 2 h 52 min',
                bars: [
                  BarChartBar(label: 'M', value: 20, tooltip: 'Mon · 20 min'),
                  BarChartBar(label: 'T', value: 0, tooltip: 'Tue · none'),
                  BarChartBar(label: 'W', value: 42, tooltip: 'Wed · 42 min'),
                  BarChartBar(label: 'T', value: 5, tooltip: 'Thu · 5 min'),
                  BarChartBar(label: 'F', value: 60, tooltip: 'Fri · 1 h'),
                  BarChartBar(label: 'S', value: 33, tooltip: 'Sat · 33 min'),
                  BarChartBar(label: 'S', value: 12, tooltip: 'Sun · 12 min'),
                ],
              ),
            ),
          ]),
          _section('Line chart', [
            _w(
              320,
              LineChart(
                topLabel: '30',
                caption: 'Pages per hour',
                labelEvery: 2,
                points: [
                  for (var i = 0; i < 10; i++)
                    LineChartPoint(
                      label: 'W${i + 1}',
                      value: i == 2 || i == 3 ? null : 12.0 + i * 2,
                      tooltip: 'Week ${i + 1}',
                    ),
                ],
              ),
            ),
          ]),
          _section('Continue pill', [
            _w(
              420,
              ContinuePill(
                title: 'Pride and Prejudice',
                caption: 'Continue reading from page 22',
                cover: _cover,
                onOpen: () {},
              ),
            ),
          ], bottomRoom: 56),
          _section('Bottom sheet surface', [
            _w(
              360,
              const BottomSheetSurface(
                child: _SheetBody(
                  text: BkColors.textHi,
                  label: 'Ink (dark chrome)',
                ),
              ),
            ),
            _w(
              360,
              BottomSheetSurface(
                color: ReaderThemes.ink.surface,
                child: _SheetBody(
                  text: ReaderThemes.ink.text,
                  label: 'Reader theme: Ink',
                ),
              ),
            ),
            _w(
              360,
              BottomSheetSurface(
                color: ReaderThemes.paper.surface,
                child: _SheetBody(
                  text: ReaderThemes.paper.text,
                  label: 'Reader theme: Paper',
                ),
              ),
            ),
          ]),
          _section('Floating tab bar + search (Android)', [
            SizedBox(
              width: 412,
              child: FloatingTabBar(
                items: _tabs,
                selectedIndex: _tab,
                onSelected: (i) => setState(() => _tab = i),
                onSearch: () {},
              ),
            ),
          ]),
          _section('Side nav (Windows)', [
            SizedBox(
              height: 620,
              child: SideNav(
                destinations: [
                  const SideNavDestination(
                    icon: Icons.home_outlined,
                    label: 'Home',
                  ),
                  const SideNavDestination(
                    icon: Icons.menu_book_outlined,
                    label: 'Library',
                    shelves: [
                      SideNavShelf(name: 'Fiction / Classics', count: 42),
                      SideNavShelf(name: 'Fiction / Modern', count: 18),
                      SideNavShelf(name: 'Philosophy', count: 7),
                    ],
                  ),
                  const SideNavDestination(
                    icon: Icons.bookmarks_outlined,
                    label: 'Vault',
                  ),
                  const SideNavDestination(
                    icon: Icons.insights_outlined,
                    label: 'Stats',
                  ),
                ],
                selectedIndex: _navIndex,
                onSelected: (i) => setState(() => _navIndex = i),
                onSearch: () {},
                onSettings: () {},
              ),
            ),
          ]),
        ],
      ),
    );
  }

  static const _tabs = [
    TabItem(icon: Icons.home_outlined, label: 'Home'),
    TabItem(icon: Icons.menu_book_outlined, label: 'Library'),
    TabItem(icon: Icons.bookmarks_outlined, label: 'Vault'),
    TabItem(icon: Icons.insights_outlined, label: 'Stats'),
  ];

  static Widget _w(double width, Widget child) =>
      SizedBox(width: width, child: child);

  Widget _section(
    String title,
    List<Widget> children, {
    String? note,
    double bottomRoom = 0,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionCaps.section(title),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: BkSpacing.s12),
            child: Text(note, style: BkText.bodySmall),
          ),
        Wrap(
          spacing: BkSpacing.s24,
          runSpacing: BkSpacing.s24,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: children,
        ),
        SizedBox(height: bottomRoom),
      ],
    );
  }
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.text, required this.label});

  final Color text;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('SHEET', style: BkText.sectionCaps.copyWith(color: text)),
        const SizedBox(height: BkSpacing.s8),
        Text(label, style: BkText.body.copyWith(color: text)),
      ],
    );
  }
}
