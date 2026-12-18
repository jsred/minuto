#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
sdk=$(./sparkle.sh)
out="$PWD/build/coverage"
mkdir -p "$out"
cp -R Resources/*.lproj "$out/"
swiftc -parse-as-library -D TESTING -swift-version 5 -target arm64-apple-macos14.0 \
    -profile-generate -profile-coverage-mapping -F "$sdk" -framework Sparkle \
    -Xlinker -rpath -Xlinker "$sdk" *.swift Tests/*.swift -o "$out/test"
rm -f "$out/tests.profraw"
LLVM_PROFILE_FILE="$out/tests.profraw" "$out/test"
xcrun llvm-profdata merge -sparse "$out/tests.profraw" -o "$out/tests.profdata"
args=("$out/test" -instr-profile="$out/tests.profdata" -ignore-filename-regex='/Tests/')
xcrun llvm-cov report "${args[@]}" | tee "$out/report.txt"
xcrun llvm-cov show "${args[@]}" -format=html -output-dir="$out/html"
xcrun llvm-cov export "${args[@]}" -summary-only > "$out/summary.json"
python3 Tests/coverage.py "$out/summary.json"
