#!/usr/bin/env bash
# Answers Android's folder picker on an emulator for integration_test/saf_notes_test.dart: waits for the system picker
# (DocumentsUI), opens the "Documents" folder, taps "Use this folder" and then "Allow". Run it beside the test.
#   bash tool/android_saf_picker.sh [device-id]
set -u
ADB="${ADB:-$LOCALAPPDATA/Android/sdk/platform-tools/adb.exe}"
DEV="${1:-emulator-5554}"
adb() { MSYS_NO_PATHCONV=1 "$ADB" -s "$DEV" "$@"; }

dump() {
  adb shell uiautomator dump /sdcard/bk_ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/bk_ui.xml 2>/dev/null
}

# Taps the centre of the first node whose text or content-desc matches $1 (case-insensitive); returns 1 when absent.
tap() {
  local xml="$1" label="$2" b
  b=$(printf '%s' "$xml" | tr '>' '>\n' | grep -i -E "(text|content-desc)=\"$label\"" | head -1 \
      | sed -n 's/.*bounds="\[\([0-9]*\),\([0-9]*\)\]\[\([0-9]*\),\([0-9]*\)\]".*/\1 \2 \3 \4/p')
  [ -z "$b" ] && return 1
  set -- $b
  adb shell input tap $(( ($1 + $3) / 2 )) $(( ($2 + $4) / 2 ))
  return 0
}

for _ in $(seq 1 120); do
  xml=$(dump)
  case "$xml" in
    *documentsui*|*DocumentsUI*) ;;
    *packageinstaller*|*permissioncontroller*) ;;
    *) sleep 1; continue ;;
  esac
  # The confirmation dialog first (it sits over the picker), then the picker's own button.
  if tap "$xml" "Allow"; then echo "tapped Allow"; exit 0; fi
  if tap "$xml" "Use this folder"; then echo "tapped Use this folder"; sleep 2; continue; fi
  if tap "$xml" "Documents"; then echo "opened Documents"; sleep 2; continue; fi
  sleep 1
done
echo "the picker was not answered" >&2
exit 1
