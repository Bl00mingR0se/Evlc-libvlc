# Upstream

The two source trees of this repository come from VideoLAN. The import (`tools/import-upstream.sh`) writes the exact commits to
`upstream.env`; this is what it was set up to import.

| | |
|---|---|
| libvlcjni | `a8d53a9151d7e4a9a5dfd0a5eb1cd92669afdc21`, from https://code.videolan.org/videolan/libvlcjni (branch `master`). The published package says `a8d53a9` in its own `res/values/values.xml`. |
| VLC | `c84ef1eda4f14f8b57a5b266b51c843cf51ed28b` (10 June 2026), from https://code.videolan.org/videolan/vlc, which https://github.com/videolan/vlc mirrors with the same hashes. It is the commit that `libvlcjni/buildsystem/get-vlc.sh` pins (`VLC_TESTED_HASH`). The library reports itself as `4.0.0-dev-37538-gc84ef1eda4`. |
| the package | `org.videolan.android:libvlc-all:4.0.0-eap29`, the file `libvlc-all-4.0.0-eap29.aar` with the SHA-256 `2033a8552d7c62c2c2deb52568c91ceb97378c532cdb69e9d457755654cbc727` |

The owner of the project had cloned the same two commits to their phone and put the folders on Google Drive
(`libvlc-all-4.0.0-eap29-source`: `libvlcjni`, `vlc-needed_for_libvlcjni`). The `.git` files there name the same two commits, so
the import takes the files from VideoLAN, not from the copy.

## What the import does to them

* `libvlcjni/` is the libvlcjni tree as it is, without its `.git` folder. The import checks that the git hash of the folder is the
  upstream tree hash. One commit afterwards takes `vlc` out of `libvlcjni/.gitignore`.
* `libvlcjni/vlc/` is the VLC tree as it is, checked the same way. libvlcjni expects VLC in this place: its own
  `buildsystem/get-vlc.sh` clones VLC into it, and the build here does not run that script.
* The six patches in `libvlcjni/libvlc/patches/` are what `get-vlc.sh` puts on VLC. They are applied as six commits
  (tag `plain-eap29`).
* The E-VLC fixes of `patches/vlc/` are applied after them as commits (tag `patched-eap29`). The patch files stay in the folder
  as a record, and `PATCHES.md` lists them.

The VLC history is not in this repository. What the build would ask git for is recorded in `upstream.env`: the version string
(`VLC_DESCRIBE`) and the commit whose name the finished contribs of VideoLAN carry (`VLC_CONTRIB_COMMIT`).

## Taking a newer fix of VideoLAN

```
git clone https://github.com/videolan/vlc.git && cd vlc
git format-patch -1 <commit> --stdout > fix.patch
cd <this repository>
git am -3 --directory=libvlcjni/vlc fix.patch
```

The files of this repository have the same blobs as upstream, so the three-way merge (`-3`) has its base. Say in the commit
message which roadmap item the fix is for, and add a row to `PATCHES.md`.
