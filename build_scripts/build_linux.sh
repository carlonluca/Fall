#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <input-dir> <output-dir>" >&2
    exit 1
fi

INPUT_DIR="$1"
OUTPUT_DIR="$2"

if [[ ! -d "$INPUT_DIR" ]]; then
    echo "Error: Input directory '$INPUT_DIR' does not exist or is not a directory." >&2
    exit 1
fi

if [[ ! -r "$INPUT_DIR" ]]; then
    echo "Error: Input directory '$INPUT_DIR' is not readable." >&2
    exit 1
fi

if [[ -e "$OUTPUT_DIR" && ! -d "$OUTPUT_DIR" ]]; then
    echo "Error: Output path '$OUTPUT_DIR' exists but is not a directory." >&2
    exit 1
fi

mkdir -p "$OUTPUT_DIR"

if [[ ! -w "$OUTPUT_DIR" ]]; then
    echo "Error: Output directory '$OUTPUT_DIR' is not writable." >&2
    exit 1
fi

echo "Building from '$INPUT_DIR' into '$OUTPUT_DIR'..."

podman build \
    --output "type=local,dest=$OUTPUT_DIR" \
    -f - "$INPUT_DIR" <<'EOF'
FROM docker.io/carlonluca/qt-dev:6.12.1 AS builder
WORKDIR /src
COPY . .

RUN mkdir -p /out \
 && cd /out \
 && /opt/qt/6.12.1/gcc_64/bin/qt-cmake /src/ -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
 && cmake --build . -j$(nproc) \
 && make install DESTDIR=AppDir \
 && mkdir -p AppDir/usr/share/icons \
 && cp /src/icons/icon_256.png AppDir/usr/share/icons/icon.png \
 && patchelf --set-rpath '/opt/qt/6.12.1/gcc_64/lib' AppDir/usr/bin/Fall \
 && python3 -m venv venv \
 && . venv/bin/activate \
 && pip3 install git+https://github.com/AppImageCrafters/appimage-builder.git \
 && appimage-builder --recipe /src/appimage/AppImageBuilder.yml \
 && echo "Built at $(date)" > /out/build-info.txt

FROM scratch
COPY --from=builder ["/out/Fall-latest-x86_64.AppImage", "/"]
COPY --from=builder /out/build-info.txt /
EOF

echo "Build complete. Artifacts saved to '$OUTPUT_DIR'."
