/// The reader's keyboard shortcuts (T721), listed in Settings > Reading. `_onKey` in `reader_screen.dart` implements
/// them; `reader_shortcuts_test.dart` presses each key that has a testable effect so this list cannot drift.
typedef ReaderShortcut = ({String keys, String does});

const readerShortcuts = <ReaderShortcut>[
  (keys: 'Page Down, Space', does: 'Next page'),
  (keys: 'Page Up', does: 'Previous page'),
  (keys: 'Arrow keys', does: 'Scroll a little (a page in paged mode)'),
  (keys: 'Home, End', does: 'Start or end of the book'),
  (keys: '+ and -', does: 'Larger or smaller text'),
  (keys: 'Ctrl+T', does: 'Contents'),
  (keys: 'Ctrl+F', does: 'Search in the book'),
  (keys: 'Ctrl+G', does: 'Go to a page or percent'),
  (keys: 'Ctrl+D', does: 'Add or remove a bookmark'),
  (keys: 'Ctrl+C', does: 'Copy the selected text'),
  (keys: 'Alt+Left', does: 'Back to where you were'),
  (keys: 'Ctrl+Space', does: 'Start or stop auto-scroll'),
  (keys: 'Up, Down', does: 'Auto-scroll faster or slower (while it runs)'),
  (
    keys: 'Esc',
    does:
        'Stop auto-scroll, clear selection, hide the menu, then close the book',
  ),
  (keys: 'Right click', does: 'Next page (mouse)'),
  (keys: 'Shift + right click', does: 'Previous page (mouse)'),
];
