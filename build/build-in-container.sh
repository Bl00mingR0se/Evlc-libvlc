#!/bin/bash
# Builds libvlc.so, libvlcjni.so and libc++_shared.so of one CPU type. It runs INSIDE VideoLAN's Android build image
# (registry.videolan.org/vlc-debian-android), the one that libvlcjni's own CI builds in, with the work folder mounted as /work:
#
#   /work/libvlcjni        libvlcjni with VLC in vlc/ (the checkout of this repository: the sources are committed here)
#   /work/out/<abi>        what this script writes
#
#   build-in-container.sh <arm64-v8a | armeabi-v7a | x86_64 | x86> [prebuilt | source]
#
# Environment (the workflow sets these, from upstream.env): VLC's history is not in this repository, so what VLC's build would ask
# git for is handed over instead:
#   VLC_CONTRIB_COMMIT   the last VLC commit that changed the contribs (the finished contribs are named after it)
#   VLC_REVISION_TEXT    the revision string of VLC (psz_vlc_changeset), written to vlc/src/revision.txt before the build
#   CONTRIBS_FILE        (mode prebuilt) the finished contribs, a file below /work that the workflow has downloaded
#
# The contribs are the libraries that VLC needs (ffmpeg and the others). They are built once per VLC version and packed
# ("finished contribs"); the build of VLC itself then takes minutes instead of hours. VideoLAN publishes that package for its own
# CI, but removes the ones of old VLC commits (the one of this VLC commit was on its server on 2026-12-13 and gone on 2026-12-19),
# so this repository keeps its own, in the release libvlc-contribs-<commit>:
#   mode prebuilt (the default)  the build of libvlcjni's CI: compile-libvlc.sh --with-prebuilt-contribs, with the finished contribs
#   mode source                  the build of VideoLAN's CI that makes the finished contribs (extras/ci/gitlab-ci.yml, job android-*):
#                                compile-libvlc.sh --package-contribs builds the contribs from vlc/contrib, packs them and goes on
#                                to build VLC; the package is copied to /work/out/contribs (hours, not minutes)
# Neither passes --release, because the published package is not a release build either: it was built with assertions
# (its libvlc.so holds the message of 210 of them), and a library that is meant to take the place of it keeps that.
# Then libvlc.so and libvlcjni.so are stripped (llvm-strip --strip-unneeded; ndk-build has already stripped them, which this only
# confirms), as the published ones are.
#
# The image is used as it is meant to be: as its own user (videolan, uid 499), which has to own /work. The workflow gives the
# folder to that user before the run and takes it back after.
set -euo pipefail

abi="${1:?the CPU type}"
mode="${2:-prebuilt}"
case "$abi" in
  arm64-v8a)   arch=arm64;  triplet=aarch64-linux-android; job=android-arm64 ;;
  armeabi-v7a) arch=arm;    triplet=arm-linux-androideabi; job=android-arm ;;
  x86_64)      arch=x86_64; triplet=x86_64-linux-android;  job=android-x86_64 ;;
  x86)         arch=x86;    triplet=i686-linux-android;    job=android-x86 ;;
  *) echo "unknown CPU type '$abi'" >&2; exit 2 ;;
esac

cd /work/libvlcjni
out="/work/out/$abi"
rm -rf "$out"
mkdir -p "$out"

echo "### the image"
echo "NDK:   $(grep '^Pkg.Revision' "$ANDROID_NDK/source.properties")"
echo "clang: $(clang --version | head -n 1)"
echo "cores: $(nproc)"
df -h /work | tail -n 1

# The last VLC commit that changed the contribs names the finished contribs. VLC's script (extras/ci/get-contrib-sha.sh) asks git
# for it (git rev-list over VLC's history), which this repository does not hold: it is recorded in upstream.env, and the
# workflow hands it over.
contrib_sha="${VLC_CONTRIB_COMMIT:?the last VLC commit that changed the contribs (upstream.env)}"
case "$mode" in
  prebuilt)
    contribs_file="${CONTRIBS_FILE:?the finished contribs (the workflow downloads them and hands over the file)}"
    if [ ! -s "$contribs_file" ]; then
      echo "the finished contribs are not at $contribs_file" >&2
      exit 4
    fi
    echo "### finished contribs: $contribs_file ($(stat -c %s "$contribs_file") bytes, sha256 $(sha256sum "$contribs_file" | cut -d' ' -f1))"
    # make prebuilt downloads with curl, which reads a local file as well
    export VLC_PREBUILT_CONTRIBS_URL="file://$contribs_file"
    contrib_flag="--with-prebuilt-contribs"
    contribs_note="finished contribs $(basename "$contribs_file")"
    ;;
  source)
    echo "### the contribs are built from the sources (vlc/contrib) and packed for later builds"
    contrib_flag="--package-contribs"
    contribs_note="built from the sources of vlc/contrib in this run"
    ;;
  *)
    echo "unknown mode '$mode' (prebuilt or source)" >&2
    exit 2
    ;;
esac

# VLC's build makes src/revision.txt with "git describe" (which has no VLC history to read here); a revision.txt that exists is
# left as it is, so the string that the workflow says is the one that the library carries.
echo "${VLC_REVISION_TEXT:?the revision string of VLC}" > vlc/src/revision.txt
echo "### revision string of VLC: $(cat vlc/src/revision.txt)"

echo "### compile-libvlc.sh -a $arch $contrib_flag"
start=$(date +%s)
# Started the way libvlcjni's CI starts it (its shebang decides which shell runs it)
[ -x ./buildsystem/compile-libvlc.sh ] || chmod +x ./buildsystem/compile-libvlc.sh
status=0
./buildsystem/compile-libvlc.sh -a "$arch" $contrib_flag || status=$?
echo "### the build took $(( $(date +%s) - start )) s, status $status"
df -h /work | tail -n 1

# In the mode source the package of the contribs is made halfway through the build (right after they are compiled), so it is
# kept even when the rest of the build fails: it is what took hours. It is named as VideoLAN names its own (VLC's CI renames it
# the same way), checked as VideoLAN's CI checks it (the archive has to list), and a SHA-256 is written beside it.
if [ "$mode" = source ]; then
  pkg="$(ls -1 "vlc/contrib/contrib-android-${triplet}"/vlc-contrib-"${triplet}"-*.tar.bz2 2>/dev/null | head -n 1 || true)"
  if [ -n "$pkg" ]; then
    mkdir -p /work/out/contribs
    name="vlc-contrib-${triplet}-${contrib_sha}.tar.bz2"
    cp "$pkg" "/work/out/contribs/$name"
    if tar tjf "/work/out/contribs/$name" > /dev/null; then
      (cd /work/out/contribs && sha256sum "$name" | tee "$name.sha256")
      ls -l "/work/out/contribs/$name"
    else
      echo "the package of the contribs does not read as an archive: $pkg" >&2
      rm -f "/work/out/contribs/$name"
    fi
  else
    echo "the build made no package of the contribs (vlc/contrib/contrib-android-${triplet}/vlc-contrib-${triplet}-*.tar.bz2)" >&2
  fi
fi
if [ "$status" != 0 ]; then
  echo "compile-libvlc.sh failed with status $status" >&2
  exit "$status"
fi

libs="libvlc/jni/libs/$abi"
ls -l "$libs"
for f in libvlc.so libvlcjni.so; do
  if [ ! -f "$libs/$f" ]; then echo "the build did not make $libs/$f" >&2; exit 5; fi
  llvm-strip --strip-unneeded -o "$out/$f" "$libs/$f"
done
# The C++ runtime is the NDK's own file and is kept as it is: the published package holds it unstripped too (9,290,184 bytes for
# arm64-v8a), and stripping it would make it a different file for nothing.
if [ -f "$libs/libc++_shared.so" ]; then
  cp "$libs/libc++_shared.so" "$out/libc++_shared.so"
else
  cp "$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/$triplet/libc++_shared.so" "$out/libc++_shared.so"
fi

{
  echo "abi:                 $abi"
  echo "built:               $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "NDK:                 $(grep '^Pkg.Revision' "$ANDROID_NDK/source.properties" | cut -d= -f2 | tr -d ' ')"
  echo "build took:          $(( $(date +%s) - start )) s"
  echo "contribs:            $contribs_note"
  echo "VLC revision string: $(cat vlc/src/revision.txt)"
  for f in libvlc.so libvlcjni.so libc++_shared.so; do
    echo "$f: as built $(stat -c %s "$libs/$f" 2>/dev/null || echo '?') bytes, delivered $(stat -c %s "$out/$f") bytes"
  done
} | tee "$out/info.txt"
chmod -R a+rX "$out"
echo "### done: $out"
