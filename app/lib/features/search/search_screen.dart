import 'package:flutter/widgets.dart';

import '../../shell/placeholder_screen.dart';

/// Placeholder until its phase builds it.
class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const PlaceholderScreen(title: 'Search', canGoBack: true);
}
