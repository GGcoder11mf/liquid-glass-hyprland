#!/bin/sh
# Sets up what the depth maker and "Remove Background" need: two models (about 280 MB) and a private Python environment.
# Everything runs on this computer; the models are loaded for one picture at a time and then gone.
set -e
D="$HOME/.local/share/macos-rice"; mkdir -p "$D/models"
get() { # NAME URL SHA256
    [ -f "$D/models/$1" ] && echo "$3  $D/models/$1" | sha256sum -c --quiet 2>/dev/null && return
    curl -fL --progress-bar -o "$D/models/$1.part" "$2"; echo "$3  $D/models/$1.part" | sha256sum -c --quiet; mv "$D/models/$1.part" "$D/models/$1"
}
get depth-anything-v2-small.onnx https://huggingface.co/onnx-community/depth-anything-v2-small/resolve/main/onnx/model.onnx afb6a5c28f3b6bf1618c6e43f02073ef9dfdc70e937502d51603e57b0a1df10c
get isnet.onnx https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-general-use.onnx 60920e99c45464f2ba57bee2ad08c919a52bbf852739e96947fbb4358c0d964a
[ -x "$D/depth/bin/python" ] || python3 -m venv "$D/depth"
"$D/depth/bin/python" -c 'import onnxruntime, numpy, PIL' 2>/dev/null || "$D/depth/bin/python" -m pip install --quiet onnxruntime numpy pillow
echo "Ready."
