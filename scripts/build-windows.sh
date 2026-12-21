#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${TARGET:-x86_64-pc-windows-msvc}"
VERSION_OVERRIDE=""

usage() {
    cat <<'EOF'
Usage: build-windows.sh [-v VERSION] [-t TARGET]

Options:
  -v, --version VERSION  Override the version used in the output filename
  -t, --target TARGET    Override the Rust compilation target
  -h, --help             Show this help
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--version)
            [[ $# -ge 2 ]] || { echo "error: $1 requires a version" >&2; usage >&2; exit 2; }
            VERSION_OVERRIDE="$2"
            shift 2
            ;;
        -t|--target)
            [[ $# -ge 2 ]] || { echo "error: $1 requires a target" >&2; usage >&2; exit 2; }
            TARGET="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "error: unknown argument: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

cd "$ROOT_DIR"

if ! command -v cargo >/dev/null 2>&1; then
    echo "error: cargo is required. Install Rust from https://rustup.rs/" >&2
    exit 1
fi

if ! command -v cargo-xwin >/dev/null 2>&1 && ! cargo xwin --help >/dev/null 2>&1; then
    echo "cargo-xwin is not installed. Installing it now..."
    cargo install cargo-xwin --locked
fi

# Ubuntu packages normally install these in /usr/bin. Also discover a versioned
# LLVM installation when clang was installed from a distribution package.
if ! command -v clang-cl >/dev/null 2>&1 || ! command -v llvm-ar >/dev/null 2>&1 || ! command -v lld-link >/dev/null 2>&1; then
    for llvm_bin in /usr/lib/llvm-*/bin; do
        if [[ -x "$llvm_bin/clang-cl" && -x "$llvm_bin/llvm-ar" && -x "$llvm_bin/lld-link" ]]; then
            export PATH="$llvm_bin:$PATH"
            break
        fi
    done
fi

for tool in clang-cl llvm-ar lld-link; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "error: $tool is required. Install clang and lld, for example:" >&2
        echo "  sudo apt-get install clang lld" >&2
        exit 1
    fi
done

echo "Building colmsg for $TARGET..."
cargo xwin build --locked --release --target "$TARGET"

VERSION="${VERSION_OVERRIDE:-$(sed -n 's/^version = "\([^"]*\)"/\1/p' Cargo.toml | head -n1)}"
OUTPUT_DIR="$ROOT_DIR/dist"
OUTPUT="$OUTPUT_DIR/colmsg-v${VERSION}-${TARGET}.exe"
mkdir -p "$OUTPUT_DIR"
install -m 0755 "target/$TARGET/release/colmsg.exe" "$OUTPUT"

echo "Built: $OUTPUT"
if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$OUTPUT"
fi
