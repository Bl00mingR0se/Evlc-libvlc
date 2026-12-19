#!/usr/bin/env bash
# Imports the sources of the libvlc rebuild from VideoLAN into this repository. It runs once, in the workflow
# "Import upstream sources (once)" (.github/workflows/import-upstream.yml), in a checkout of this repository.
#
#   LIBVLCJNI_COMMIT=<40 hex digits> tools/import-upstream.sh
#
# Environment:
#   LIBVLCJNI_COMMIT  the libvlcjni commit to import (required)
#   LIBVLCJNI_URL     default https://code.videolan.org/videolan/libvlcjni.git
#   VLC_MIRROR        default https://github.com/videolan/vlc.git (VideoLAN's mirror: the same commit hashes as code.videolan.org)
#   NO_PUSH           set to anything: make the commits and stop before the push (for trying the script on a local copy)
#
# The VLC commit is not chosen here: it is the one that buildsystem/get-vlc.sh of that libvlcjni commit pins (VLC_TESTED_HASH).
#
# What it adds to the history of the checked-out branch, in this order:
#   libvlcjni/             "Import libvlcjni <commit>"   the files as they are upstream
#                          "libvlcjni/.gitignore: ..."    "vlc" taken out of it: the VLC sources are part of this repository
#   libvlcjni/vlc/         "Import VLC <commit>"          the files as they are upstream
#                          one commit for each of the six patches of libvlcjni (libvlcjni/libvlc/patches/*.patch), which is
#                          what libvlcjni's buildsystem/get-vlc.sh does to VLC                         -> tag plain-eap29
#                          one commit for each patch of patches/vlc, in the order of series.txt         -> tag patched-eap29
#   upstream.env           the facts of the upstream commits that the build reads
#
# Nothing is pushed until everything has been made and checked, so a failure leaves this repository as it was. Before any patch
# is applied, the two imported trees are compared by their git hash with the upstream trees: the import has to be byte for byte.
set -euo pipefail

LIBVLCJNI_URL="${LIBVLCJNI_URL:-https://code.videolan.org/videolan/libvlcjni.git}"
LIBVLCJNI_COMMIT="${LIBVLCJNI_COMMIT:?the libvlcjni commit}"
VLC_MIRROR="${VLC_MIRROR:-https://github.com/videolan/vlc.git}"

repo="$(git rev-parse --show-toplevel)"
cd "$repo"
work="${RUNNER_TEMP:-$(mktemp -d)}/upstream"
rm -rf "$work"
mkdir -p "$work"

if [ -e libvlcjni ]; then
  echo "libvlcjni/ is already part of this repository: nothing to import"
  exit 0
fi
if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "the checkout is not clean" >&2
  exit 2
fi
branch="$(git rev-parse --abbrev-ref HEAD)"
[ "$branch" != HEAD ] || branch=main

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

trailers="Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01FusuAenNUg8YHjZ4pHTDrX"

# code.videolan.org and GitHub answer "429" or hang up now and then: a few rounds, growing waits. A failed clone leaves a
# half-made folder behind, so every round starts with an empty place.
clone() {
  local url="$1" dest="$2" n
  shift 2
  for n in 1 2 3 4; do
    rm -rf "$dest"
    git clone --quiet "$@" "$url" "$dest" && return 0
    echo "  (attempt $n of the clone of $url failed)" >&2
    sleep $((n * 20))
  done
  return 1
}

echo "### libvlcjni $LIBVLCJNI_COMMIT"
clone "$LIBVLCJNI_URL" "$work/libvlcjni"
git -C "$work/libvlcjni" checkout --quiet "$LIBVLCJNI_COMMIT"
jni_head="$(git -C "$work/libvlcjni" rev-parse HEAD)"
case "$jni_head" in "$LIBVLCJNI_COMMIT"*) ;; *) echo "the checkout is $jni_head, not $LIBVLCJNI_COMMIT" >&2; exit 3 ;; esac
jni_subject="$(git -C "$work/libvlcjni" log -1 --format=%s)"
jni_date="$(git -C "$work/libvlcjni" log -1 --format=%cI)"
jni_tree="$(git -C "$work/libvlcjni" rev-parse 'HEAD^{tree}')"
pin="$(sed -n 's/^VLC_TESTED_HASH=//p' "$work/libvlcjni/buildsystem/get-vlc.sh" | head -n 1 | tr -d "\"' \r")"
if ! [[ "$pin" =~ ^[0-9a-f]{7,40}$ ]]; then
  echo "no usable VLC_TESTED_HASH ('$pin') in buildsystem/get-vlc.sh of libvlcjni" >&2
  exit 3
fi

echo "### VLC $pin (pinned by libvlcjni)"
# History without file contents: the contrib commit and the version string below need the history, the checkout fetches the
# files of the one commit.
clone "$VLC_MIRROR" "$work/vlc" --filter=blob:none --no-checkout
for n in 1 2 3 4; do
  git -C "$work/vlc" checkout --quiet "$pin" && break
  [ "$n" -lt 4 ] || { echo "the checkout of VLC $pin failed" >&2; exit 3; }
  echo "  (attempt $n of the checkout failed)" >&2
  sleep $((n * 20))
done
vlc_head="$(git -C "$work/vlc" rev-parse HEAD)"
vlc_tree="$(git -C "$work/vlc" rev-parse 'HEAD^{tree}')"
vlc_subject="$(git -C "$work/vlc" log -1 --format=%s)"
vlc_date="$(git -C "$work/vlc" log -1 --format=%cI)"
vlc_describe="$(git -C "$work/vlc" describe --tags --long)"
vlc_describe10="$(git -C "$work/vlc" describe --tags --long --abbrev=10)"
# the last VLC commit that changed the contribs: the finished contribs of VideoLAN are named after it
vlc_contrib="$(git -C "$work/vlc" rev-list -1 HEAD -- extras/tools contrib extras/ci)"

{
  echo "libvlcjni:        $jni_head ($jni_date) $jni_subject"
  echo "                  tree $jni_tree"
  echo "VLC:              $vlc_head ($vlc_date) $vlc_subject"
  echo "                  tree $vlc_tree"
  echo "VLC describe:     $vlc_describe  /  $vlc_describe10"
  echo "contrib commit:   $vlc_contrib"
  echo "files:            libvlcjni $(git -C "$work/libvlcjni" ls-files | wc -l), VLC $(git -C "$work/vlc" ls-files | wc -l)"
}

# GitHub refuses a file over 100 MB
big="$(find "$work/libvlcjni" "$work/vlc" -path '*/.git' -prune -o -type f -size +90M -print | head -n 5)"
if [ -n "$big" ]; then
  echo "files over 90 MB:" >&2
  echo "$big" >&2
  exit 4
fi

echo "### commit: libvlcjni"
mkdir libvlcjni
cp -a "$work/libvlcjni/." libvlcjni/
rm -rf libvlcjni/.git
git add -f -A libvlcjni
ours="$(git write-tree --prefix=libvlcjni/)"
if [ "$ours" != "$jni_tree" ]; then
  echo "the imported libvlcjni tree $ours is not the upstream tree $jni_tree" >&2
  exit 5
fi
git commit -q -F - <<EOF
Import libvlcjni ${jni_head:0:10}

libvlcjni at commit $jni_head
of $LIBVLCJNI_URL
($jni_subject, $jni_date), the commit that the published package
libvlc-all 4.0.0-eap29 was built from. The files are as upstream has them, without the .git folder
(the git hash of the folder is the upstream tree $jni_tree).

$trailers
EOF

# libvlcjni ignores the folder vlc (its get-vlc.sh clones VLC into it). Here the VLC sources are part of the repository, and a
# new file in them must not be ignored.
if [ -f libvlcjni/.gitignore ] && grep -Eq '^/?vlc/?$' libvlcjni/.gitignore; then
  echo "### commit: libvlcjni/.gitignore"
  sed -i -E '/^\/?vlc\/?$/d' libvlcjni/.gitignore
  git add libvlcjni/.gitignore
  git commit -q -F - <<EOF
libvlcjni/.gitignore: do not ignore vlc/

The VLC sources are part of this repository (libvlcjni/vlc), and new files in them have to be added without a force.

$trailers
EOF
fi

echo "### commit: VLC"
mkdir libvlcjni/vlc
cp -a "$work/vlc/." libvlcjni/vlc/
rm -rf libvlcjni/vlc/.git
git add -f -A libvlcjni/vlc
ours="$(git write-tree --prefix=libvlcjni/vlc/)"
if [ "$ours" != "$vlc_tree" ]; then
  echo "the imported VLC tree $ours is not the upstream tree $vlc_tree" >&2
  exit 5
fi
git commit -q -F - <<EOF
Import VLC ${vlc_head:0:10} into libvlcjni/vlc

VLC at commit $vlc_head
of $VLC_MIRROR
($vlc_subject, $vlc_date),
the commit that libvlcjni pins in buildsystem/get-vlc.sh (VLC_TESTED_HASH). The files are as upstream has them, without the
.git folder (the git hash of the folder is the upstream tree $vlc_tree). The library reports itself as $vlc_describe10.

$trailers
EOF

apply_patch() {
  local p="$1"
  echo "  $(basename "$p")"
  if ! git am --quiet --directory=libvlcjni/vlc "$p"; then
    echo "the patch $p does not apply:" >&2
    git am --show-current-patch=diff 2>&1 | head -n 60 >&2 || true
    git am --abort || true
    exit 7
  fi
}

echo "### the six patches of libvlcjni"
shopt -s nullglob
jni_patches=(libvlcjni/libvlc/patches/*.patch)
if [ "${#jni_patches[@]}" -eq 0 ]; then
  echo "no patches of libvlcjni found in libvlcjni/libvlc/patches" >&2
  exit 6
fi
for p in "${jni_patches[@]}"; do apply_patch "$p"; done
git tag -a plain-eap29 -m "VLC ${vlc_head:0:10} with the ${#jni_patches[@]} patches of libvlcjni: the sources of the published package libvlc-all 4.0.0-eap29"

echo "### the E-VLC patches"
mapfile -t series < <(grep -v -e '^#' -e '^[[:space:]]*$' patches/vlc/series.txt | cut -f1)
for f in "${series[@]}"; do apply_patch "patches/vlc/$f"; done
git tag -a patched-eap29 -m "plain-eap29 and the ${#series[@]} patches of patches/vlc as commits"

echo "### upstream.env"
cat > upstream.env <<EOF
# The upstream commits of the sources in this repository. Written by tools/import-upstream.sh; the build reads it.
# VLC's history is not in this repository, so what the build would ask git for is recorded here.
LIBVLCJNI_URL=$LIBVLCJNI_URL
LIBVLCJNI_COMMIT=$jni_head
VLC_MIRROR=$VLC_MIRROR
VLC_COMMIT=$vlc_head
# the version string of VLC at that commit (git describe --tags --long)
VLC_DESCRIBE=$vlc_describe
VLC_DESCRIBE10=$vlc_describe10
# the last VLC commit that changed the contribs: VideoLAN's finished contribs are named after it
VLC_CONTRIB_COMMIT=$vlc_contrib
EOF
git add upstream.env
git commit -q -F - <<EOF
Record the upstream facts (upstream.env)

$trailers
EOF

echo "### the new history"
git log --format='  %h %an: %s' "$(git rev-parse "$branch"~0)" | head -n 40
echo "files: libvlcjni/vlc $(git ls-files libvlcjni/vlc | wc -l), libvlcjni $(git ls-files libvlcjni | wc -l)"

if [ -n "${NO_PUSH:-}" ]; then
  echo "NO_PUSH is set: stopping before the push"
  exit 0
fi
echo "### push"
git -c http.postBuffer=524288000 push origin "HEAD:refs/heads/$branch"
git -c http.postBuffer=524288000 push origin plain-eap29 patched-eap29
echo "### done"
