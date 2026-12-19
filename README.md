# Evlc-libvlc

The libvlc engine of [E-VLC](https://github.com/Bl00mingR0se/Evlc-android), built from source.

E-VLC plays media with libvlc, the engine of VLC. VideoLAN publishes libvlc for Android only as a finished package,
`org.videolan.android:libvlc-all`. The newest libvlc 4 package, `4.0.0-eap29`, was built on 10 June 2026 and several problems of
E-VLC are in its native code, where the app cannot reach them. This repository holds the source that package was built from,
the fixes that E-VLC needs as ordinary commits, and the recipe that builds it.

The first, patch-file version of this work is the folder `libvlc-build/` of Evlc-android. The app moves over to this repository
only after a build from here has been tried on a phone.

## What is here

| Path | What it is |
|---|---|
| `libvlcjni/` | libvlcjni (the Java and JNI layer of libvlc) at commit `a8d53a9151`, as VideoLAN has it |
| `libvlcjni/vlc/` | VLC at commit `c84ef1eda4`, the commit that libvlcjni pins: first as VideoLAN has it, then the six patches of libvlcjni, then the E-VLC fixes, each of them a commit with its author and message |
| `patches/vlc/` | the E-VLC fixes as patch files, the input of the import. They are commits now; the folder stays as a record |
| `upstream.env` | the facts about the upstream commits that the build reads (written by the import) |
| `tools/import-upstream.sh` | the import, run once by the workflow `import-upstream.yml` |
| `UPSTREAM.md` | where the sources come from, and how to take a newer fix of VideoLAN |
| `PATCHES.md` | every change of E-VLC with its reason |

Tags: `plain-eap29` is VLC as VideoLAN built the package (the six patches of libvlcjni included). `patched-eap29` is that plus the
E-VLC fixes.

## Phases

| | What | State |
|---|---|---|
| R0 | the repository, and the import of the sources from VideoLAN | in progress |
| R1 | build in VideoLAN's build image, compare with the published package, publish a release | planned |
| R2 | debugging tools: libraries with symbols kept by build id, a workflow that reads a crash log, log lines, an optional AddressSanitizer build | planned |
| R3 | the native fixes of the E-VLC roadmap, one commit each | planned |
| R4 | rebuild the contribs that carry a patch of ours (libsmb2) | planned |
| R5 | the E-VLC app takes its libvlc from here | planned, after a test on a phone |
| R6 | a monthly look at what VideoLAN has fixed since | planned |

## Workflows

Each one starts when its settings file is changed and pushed, or by hand from the Actions page. Every run publishes its log on
a branch (`ci-import`, ...) so that it can be read without the Actions page.

| Workflow | Settings file | |
|---|---|---|
| `import-upstream.yml` | `import-trigger.txt` | imports the sources (once) |

## Licence

libvlc, VLC and libvlcjni are free software under the GNU Lesser General Public License, version 2.1 or later; the licence
files are in `libvlcjni/` and `libvlcjni/vlc/`. A library built from this repository is a modified copy: VideoLAN did not make
it and does not support it. The scripts, workflows and documents that E-VLC adds outside `libvlcjni/` come from the Evlc-android
repository and have its licence, the GNU General Public License, version 2 (the file `COPYING` there). The E-VLC patches to VLC
are under the licence of the files they change.
