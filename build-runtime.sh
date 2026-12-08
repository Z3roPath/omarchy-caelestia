#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
stage=$(cd -- "$1" && pwd -P)
bundle="$stage/runtime"
prefix="$bundle/prefix"
jobs=${CAELESTIA_BUILD_JOBS:-3}
mkdir -p "$stage/src" "$prefix/share/fonts"
cd "$stage"

fetch() {
    local name=$1 url=$2 revision=$3
    git init -q "src/$name"
    git -C "src/$name" fetch -q --depth=1 "$url" "$revision"
    git -C "src/$name" checkout -q --detach FETCH_HEAD
    test "$(git -C "src/$name" rev-parse HEAD)" = "$revision"
}

fetch quickshell https://git.outfoxxed.me/quickshell/quickshell.git 9b0f339b19057f4731bf3b48293307d7ef241671
fetch shell https://github.com/caelestia-dots/shell.git d999d4878ee4cec134168e60d913714566a8cfa6
fetch cava https://github.com/LukashonakV/cava.git 8d6e963db9cd29c2b3b5a5df1e46bb65c410f9cc
fetch m3shapes https://github.com/soramanew/m3shapes.git 8a6fe8961749887d677700b6508e0c9249968b7e
fetch cli https://github.com/caelestia-dots/cli.git 5965ae2108589397113bf22b6128c5fa11d28a7b

git -C src/shell apply --check "$repo/patches/nexus-omarchy.patch"
git -C src/shell apply "$repo/patches/nexus-omarchy.patch"

export CMAKE_PREFIX_PATH="$prefix${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"
export PKG_CONFIG_PATH="$prefix/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export LD_LIBRARY_PATH="$prefix/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export UV_CACHE_DIR="$stage/uv-cache"
export CC=/usr/bin/gcc CXX=/usr/bin/g++

build_cmake() {
    local name=$1
    shift
    cmake -G Ninja -S "src/$name" -B "build/$name" -DCMAKE_BUILD_TYPE=Release \
        "-DCMAKE_INSTALL_PREFIX=$prefix" -DCMAKE_INSTALL_LIBDIR=lib "$@"
    cmake --build "build/$name" --parallel "$jobs"
    cmake --install "build/$name"
}
build_cmake quickshell -DINSTALL_QML_PREFIX=lib/qt6/qml
ln -sfn quickshell "$prefix/bin/qs"
build_cmake m3shapes

meson setup build/cava src/cava --prefix "$prefix" --libdir lib \
    -Dbuild_target=lib -Dauto_features=disabled -Dinput_pipewire=enabled -Dcava_font=false
meson compile -C build/cava -j "$jobs"
meson install -C build/cava
sed -i 's|^Cflags:.*|Cflags: -I${includedir}|' "$prefix/lib/pkgconfig/libcava.pc"
build_cmake shell -DVERSION=2.5.0

SETUPTOOLS_SCM_PRETEND_VERSION=1.0.0 uv pip install --python /usr/bin/python3 \
    --target "$prefix/lib/python" "$stage/src/cli" 'pillow==13.0.0' 'materialyoucolor==3.1.0'
install -m755 "$repo/runtime/caelestia" "$prefix/bin/caelestia"
install -m755 "$repo/runtime/"{run-private,shell-toggle,menu-catalog.cjs} "$bundle/"
install -m644 "$repo/runtime/fonts.conf" "$prefix/"
curl --fail --show-error --silent --location --retry 2 \
    'https://raw.githubusercontent.com/google/material-design-icons/master/variablefont/MaterialSymbolsRounded%5BFILL,GRAD,opsz,wght%5D.ttf' \
    --output "$prefix/share/fonts/MaterialSymbolsRounded.ttf"
curl --fail --show-error --silent --location --retry 2 \
    'https://raw.githubusercontent.com/google/fonts/main/ofl/rubik/Rubik%5Bwght%5D.ttf' \
    --output "$prefix/share/fonts/Rubik.ttf"
fc-scan --format '%{family}' "$prefix/share/fonts/MaterialSymbolsRounded.ttf" | grep -Fq 'Material Symbols Rounded'
fc-scan --format '%{family}' "$prefix/share/fonts/Rubik.ttf" | grep -Fq 'Rubik'
"$bundle/run-private" --version
"$bundle/menu-catalog.cjs" list install.ai | jq -e '.rows | length == 2' >/dev/null
