#!/bin/sh
# Sets up what the depth maker, "Remove Background" and tab groups by topic need: the models (about 300 MB) and a private Python environment.
# Everything runs on this computer; the models are loaded for one picture at a time and then gone.
set -e
D="$HOME/.local/share/macos-rice"; mkdir -p "$D/models"
get() { # NAME URL SHA256
    [ -f "$D/models/$1" ] && echo "$3  $D/models/$1" | sha256sum -c --quiet 2>/dev/null && return
    curl -fL --progress-bar -o "$D/models/$1.part" "$2"; echo "$3  $D/models/$1.part" | sha256sum -c --quiet; mv "$D/models/$1.part" "$D/models/$1"
}
get depth-anything-v2-small.onnx https://huggingface.co/onnx-community/depth-anything-v2-small/resolve/main/onnx/model.onnx afb6a5c28f3b6bf1618c6e43f02073ef9dfdc70e937502d51603e57b0a1df10c
get isnet.onnx https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-general-use.onnx 60920e99c45464f2ba57bee2ad08c919a52bbf852739e96947fbb4358c0d964a
# what browser tabs are about (scripts/topics.py), 23 MB
get topics.onnx https://huggingface.co/Xenova/all-MiniLM-L6-v2/resolve/main/onnx/model_quantized.onnx afdb6f1a0e45b715d0bb9b11772f032c399babd23bfc31fed1c170afc848bdb1
get topics-vocab.txt https://huggingface.co/Xenova/all-MiniLM-L6-v2/resolve/main/vocab.txt 07eced375cec144d27c900241f3e339478dec958f92fddbc551f295c992038a3
[ -x "$D/depth/bin/python" ] || python3 -m venv "$D/depth"
"$D/depth/bin/python" -c 'import onnxruntime, numpy, PIL' 2>/dev/null || "$D/depth/bin/python" -m pip install --quiet onnxruntime numpy pillow
echo "Ready."
