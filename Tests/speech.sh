#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
say -v Paulina -o "$out/es.aiff" 'Hoy hablamos del proyecto de prueba. Decidimos publicar el martes. Ana va a preparar el informe para el viernes.'
say -v Samantha -o "$out/en.aiff" 'Welcome to our test meeting. We decided to launch on Tuesday. Alex will prepare the report by Friday.'
swiftc -parse-as-library -O -D SPEECH_SMOKE -target arm64-apple-macos26.0 Capture.swift Minutes.swift Tests/SpeechSmoke.swift -o "$out/check"
"$out/check" "$out"
