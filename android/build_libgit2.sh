#!/usr/bin/env bash
# Cross-compiles libgit2 1.5.0 for the four Android ABIs Flutter targets
# and drops the resulting libgit2-1.5.0.so into android/src/main/jniLibs/.
#
# Prerequisites:
#   - ANDROID_NDK_HOME pointing at an NDK r25c or newer
#   - cmake >= 3.20, ninja, git on $PATH
#   - libgit2 1.5.0 source checked out under $LIBGIT2_SRC
#     (default: /tmp/libgit2-1.5.0; the script clones if missing)
#
# Usage:
#   ANDROID_NDK_HOME=/path/to/ndk ./android/build_libgit2.sh
#
# The build is intentionally minimal — TLS and SSH backends are off, so
# the produced .so supports local-repo operations (status, diff, log)
# but NOT remote https/ssh clones. Adding mbedtls + libssh2 cross-builds
# is a follow-up; see TODO at the bottom of this script.

set -euo pipefail

LIBGIT2_VERSION="${LIBGIT2_VERSION:-1.5.0}"
LIBGIT2_SRC="${LIBGIT2_SRC:-/tmp/libgit2-${LIBGIT2_VERSION}}"
ANDROID_PLATFORM="${ANDROID_PLATFORM:-android-24}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
JNILIBS_DIR="${SCRIPT_DIR}/src/main/jniLibs"

if [[ -z "${ANDROID_NDK_HOME:-}" ]]; then
    echo "error: ANDROID_NDK_HOME is not set" >&2
    exit 1
fi

if [[ ! -d "${LIBGIT2_SRC}" ]]; then
    echo "==> Cloning libgit2 ${LIBGIT2_VERSION} into ${LIBGIT2_SRC}"
    git clone --depth 1 --branch "v${LIBGIT2_VERSION}" \
        https://github.com/libgit2/libgit2.git "${LIBGIT2_SRC}"
fi

echo "==> Forcing libgit2 C targets to C99 for modern Android NDK headers"
find "${LIBGIT2_SRC}" -name CMakeLists.txt -print0 \
    | xargs -0 perl -0pi -e 's/C_STANDARD 90/C_STANDARD 99/g'

build_abi() {
    local abi="$1"
    local build_dir="${LIBGIT2_SRC}/build-android-${abi}"

    echo "==> Building libgit2 for ${abi}"
    rm -rf "${build_dir}"
    mkdir -p "${build_dir}"

    cmake -S "${LIBGIT2_SRC}" -B "${build_dir}" \
        -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="${ANDROID_NDK_HOME}/build/cmake/android.toolchain.cmake" \
        -DANDROID_ABI="${abi}" \
        -DANDROID_PLATFORM="${ANDROID_PLATFORM}" \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_TESTS=OFF \
        -DBUILD_CLI=OFF \
        -DUSE_HTTPS=OFF \
        -DUSE_SSH=OFF \
        -DUSE_ICONV=OFF \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_STANDARD=99 \
        -DCMAKE_C_EXTENSIONS=ON \
        -DCMAKE_C_FLAGS_INIT="-std=gnu99"

    cmake --build "${build_dir}" --parallel

    local so_src="${build_dir}/libgit2.so"
    if [[ ! -f "${so_src}" ]]; then
        # Some libgit2 versions emit a versioned filename.
        so_src=$(ls "${build_dir}"/libgit2.so.* 2>/dev/null | head -n1 || true)
    fi
    if [[ -z "${so_src}" || ! -f "${so_src}" ]]; then
        echo "error: libgit2.so not found in ${build_dir}" >&2
        exit 1
    fi

    local dest="${JNILIBS_DIR}/${abi}/libgit2-${LIBGIT2_VERSION}.so"
    cp "${so_src}" "${dest}"
    "${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/"*/bin/llvm-strip "${dest}"
    echo "    wrote $(du -h "${dest}" | awk '{print $1}') -> ${dest}"
}

for abi in arm64-v8a armeabi-v7a x86_64; do
    build_abi "${abi}"
done

cat <<EOF

==> Done. libgit2-${LIBGIT2_VERSION}.so produced under:
$(find "${JNILIBS_DIR}" -name "libgit2-${LIBGIT2_VERSION}.so" | sed 's/^/    /')

TODO follow-ups:
  - Add mbedtls Android cross-build and re-enable USE_HTTPS=mbedtls so
    remote https clones work.
  - Add libssh2 Android cross-build and re-enable USE_SSH=ON for
    git@... clones (note: dartssh2 covers most SSH needs in ShellScope
    so this is lower priority).
  - Wire this script into CI (GitHub Actions matrix per ABI).
EOF
