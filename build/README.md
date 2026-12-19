# The libvlc rebuild

This folder builds libvlc (the engine of VLC) from the sources that are committed in this repository: `libvlcjni/` with VLC in
`libvlcjni/vlc/`. The two upstream commits are in `upstream.env`. The fixes of E-VLC are ordinary commits on top of them (list: `PATCHES.md`).

* `build-in-container.sh`: runs inside VideoLAN's Android build image, as libvlcjni's own CI does: VideoLAN's finished contribs, then
  `compile-libvlc.sh`, then the libraries stripped as the published package has them. It is not a release build, because the
  published package is not one either (assertions on). VLC's history is not in this repository, so two things that VLC's build
  would ask git for are handed over from `upstream.env`: the commit of the contribs and the revision string.
* `compare-libs.py`: compares rebuilt libraries with the published ones (size, compiler, alignment, sections, exported symbols).
* `assemble-aar.py`: puts the rebuilt libraries into a copy of the published package and writes the Maven files and `SHA256SUMS`.
* `build-trigger.txt`: the settings. Push a change to it and the workflow `.github/workflows/libvlc-build.yml` ("libvlc rebuild") runs.

## The two variants

* `plain`: the tag `plain-eap29`, VLC at the commit of the published package with the six patches of libvlcjni. It must match the
  published library: same compiler, same alignment of the segments, same exported symbols, same number of assertion messages.
* `patched`: this commit (the tag `patched-eap29` plus whatever was committed since).

## Where the answers are

Each build job publishes its log on the branch `libvlc-build-<cpu type>-<variant>`. The comparison, the sources and the report of
the assembled package are on the branch `libvlc-build`. With `publish=yes` the patched package is published as the release
`libvlc-rebuilt-4.0.0-eap29` of this repository (the app repository has an earlier one of the same name, made before this
repository existed).
