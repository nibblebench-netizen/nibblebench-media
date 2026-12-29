set -e
mkdir -p results; R=$PWD/results; cd moon-whale/ios
sw_vers; xcodebuild -version; START=$(date +%s)
A=/tmp/MoonWhale.app; mkdir -p $A
time xcrun -sdk iphonesimulator swiftc -O -parse-as-library -target $(uname -m)-apple-ios17.0-simulator Game.swift App.swift -o $A/MoonWhale
cp Info.plist $A/; for s in 2 3; do sips -z $((60*s)) $((60*s)) icon.png --out $A/Icon60@${s}x.png >/dev/null; done
codesign -s - $A; echo "BUILD SECONDS $(( $(date +%s) - START ))"
xcrun simctl list devices available | grep -E "iPhone|iPad" | head -20
rec() { # name, device
  U=$(xcrun simctl list devices available | grep -F "$2 (" | head -1 | grep -oE '[0-9A-F-]{36}'); echo "DEVICE $2 $U"
  xcrun simctl boot $U; xcrun simctl bootstatus $U -b | tail -1; sleep 20
  xcrun simctl install $U $A; sleep 6
  xcrun simctl io $U screenshot $R/$1-home.png
  xcrun simctl io $U recordVideo --codec h264 --force $R/$1.mov & P=$!; sleep 5
  xcrun simctl launch $U media.nibblebench.moonwhale -autopilot; sleep 8
  xcrun simctl io $U screenshot $R/$1-play.png; sleep 64
  kill -INT $P; wait $P || true; xcrun simctl shutdown $U
}
PHONE=$(xcrun simctl list devices available | grep -oE "iPhone [0-9]+ Pro \(" | tail -1 | sed 's/ ($//'); PAD=$(xcrun simctl list devices available | grep -oE "iPad (Air|Pro) [^(]*\([^)]*\)[^(]*" | head -1 | sed 's/ *$//')
rec phone "$PHONE"; ls -la $R
