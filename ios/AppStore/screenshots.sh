#!/bin/zsh
# App Store screenshots, 6.9" (1320×2868), in English, Russian and Ukrainian,
# from a Debug build reading production. Writes ios/AppStore/screenshots/<lang>/.
#   ios/AppStore/screenshots.sh
set -euo pipefail

here=${0:A:h}
ios=${here:h}
out=$here/screenshots
build=${TMPDIR:-/tmp}/bhaktividya-screenshots
app=$build/Build/Products/Debug-iphonesimulator/Bhaktividya.app
bundle=pro.intentio.shravanam
device_name="Bhaktividya 6.9"

# A Pro Max of the newest runtime, made once.
runtime=$(xcrun simctl list runtimes -j | python3 -c '
import json, sys
ios = [r for r in json.load(sys.stdin)["runtimes"] if r["platform"] == "iOS" and r["isAvailable"]]
print(max(ios, key=lambda r: [int(n) for n in r["version"].split(".")])["identifier"])')
sim=$(xcrun simctl list devices -j | python3 -c "
import json, sys
for d in json.load(sys.stdin)['devices'].get('$runtime', []):
    if d['name'] == '$device_name': print(d['udid'])")
if [[ -z $sim ]]; then
  sim=$(xcrun simctl create "$device_name" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max "$runtime")
fi

xcodebuild -project "$ios/Bhaktividya.xcodeproj" -scheme Bhaktividya -configuration Debug \
  -sdk iphonesimulator -destination "id=$sim" -derivedDataPath "$build" \
  API_BASE_URL=https://bhaktividya.intentio.pro build -quiet

xcrun simctl boot "$sim" 2>/dev/null || true
xcrun simctl bootstatus "$sim" -b >/dev/null
xcrun simctl ui "$sim" appearance dark
xcrun simctl status_bar "$sim" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularMode active --cellularBars 4 --dataNetwork wifi
# shot <file> <seconds to wait> <launch arguments…>
shot() {
  local file=$1 wait=$2; shift 2
  xcrun simctl terminate "$sim" "$bundle" 2>/dev/null || true
  xcrun simctl launch "$sim" "$bundle" -AppleLanguages "($lang)" "$@" >/dev/null
  sleep "$wait"
  xcrun simctl io "$sim" screenshot "$out/$lang/$file" >/dev/null 2>&1
  echo "$lang/$file"
}

for lang in en ru uk; do
  mkdir -p "$out/$lang"
  # Fresh each time: no history carried over from another language.
  # and a new listener: the keychain outlives the app, and the server would
  # sync the last one's history back.
  xcrun simctl uninstall "$sim" "$bundle" 2>/dev/null || true
  xcrun simctl keychain "$sim" reset
  xcrun simctl install "$sim" "$app"
  # The English topic for English, the Russian one otherwise (Bhagavad-gita, Prabhupada).
  [[ $lang == en ]] && topic=29 || topic=45
  shot 2-player.png 12 -debugOpen play:$topic
  shot 1-home.png 14 -debugOpen play:$topic -debugClosePlayer YES
  shot 3-topic.png 9 -debugTab lecturers -debugOpen topic:$topic
  shot 4-lecturers.png 8 -debugTab lecturers
  shot 5-history.png 8 -debugTab history
done

xcrun simctl status_bar "$sim" clear
echo "Done: $out"
