#!/bin/sh
# Sets up Look Up and reading aloud: the dictionary (WordNet, 16 MB) and a natural voice (piper, 63 MB).
# Everything runs on this computer afterwards.
set -e
D="$HOME/.local/share/macos-rice"; S=$(dirname "$(readlink -f "$0")"); mkdir -p "$D/models"
if [ ! -s "$D/dict.db" ]; then
    T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
    curl -fL --progress-bar -o "$T/wn.tgz" https://wordnetcode.princeton.edu/wn3.1.dict.tar.gz
    echo "3f7d8be8ef6ecc7167d39b10d66954ec734280b5bdcd57f7d9eafe429d11c22a  $T/wn.tgz" | sha256sum -c --quiet
    tar xzf "$T/wn.tgz" -C "$T"; python3 -I "$S/words.py" build-dict "$T/dict"
fi
if [ ! -x "$D/voice/bin/python" ]; then
    if command -v uv >/dev/null; then uv venv -q --python 3.12 "$D/voice"; else python3 -m venv "$D/voice"; fi
fi
"$D/voice/bin/python" -c 'import piper' 2>/dev/null || {
    if command -v uv >/dev/null; then uv pip install -q --python "$D/voice/bin/python" piper-tts
    else "$D/voice/bin/python" -m pip install -q piper-tts; fi; }
V=https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/amy/medium/en_US-amy-medium.onnx
[ -s "$D/models/voice-en.onnx.json" ] || { curl -fL --progress-bar -o "$D/models/voice.part" "$V"; curl -fsL -o "$D/models/voice.json.part" "$V.json"; mv "$D/models/voice.part" "$D/models/voice-en.onnx"; mv "$D/models/voice.json.part" "$D/models/voice-en.onnx.json"; }
echo "Ready."
