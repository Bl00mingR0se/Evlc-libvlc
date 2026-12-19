# Changes of E-VLC to VLC

Every change that E-VLC makes to the sources of VideoLAN, in the order in which it was applied. The first twelve were taken from
VLC's own history, after the commit that the published package was built from; each one is a commit here with the author, the
date and the message that VideoLAN gave it, and a note of E-VLC. The roadmap numbers are those of the E-VLC project.

| # | Change | Roadmap | VLC commit | What it fixes |
|---|---|---|---|---|
| 1 | preparser: hold the request before submitting it | crash | `ee4c2d8e66a9` | a race in the preparser that ended the app six times on 6 December 2026; it replaces a three-word repair of the compiled library |
| 2 | audio_output: apply the output delay first | 8 | `21bc9c4720a2` | the output delay was applied after the first block's play date had been converted, so the first block ignored it; on a slave clock that made a drift equal to the delay and started the resampler right after the start |
| 3 | aout: account for drained filter samples | 8 | `8b56c47860cf` | the samples that the filters give back at the end of a stream were not counted |
| 4 | aout: fix the stream delay at rate not 1 | 8 | `486fbfbe8352` | the delay of the audio stream was computed wrongly at a speed other than 1 |
| 5 | audio_output: stop resampling on flush | 8 | `ddfc5e96b8c8` | after a seek the resampling of the old timeline kept being applied to the new one |
| 6 | audio_output: keep clock_id in sync on seek | 7 | `95ca11a5bfa3` | the audio clock kept a stale id after a seek (silence right after the seek) |
| 7 | es_out: scale preroll clock origin by the rate | 8 | `77a5cc11b432` | after buffering the clock was started without the playback speed (a long stall at 0.25x, buffering again above 1x). Adapted: this VLC has `b_paused` where today's has `EsOutIsPaused()` |
| 8 | decoder: acknowledge all pause requests | 7 | `7e78a995b1a5` | a pause and a resume in quick succession could leave the last request unacknowledged, which hangs the player (about 2 percent of VideoLAN's test runs) |
| 9 | decoder: do not drain the audio output again before a flush | 7 | `94213560f8fc` | the audio output was drained a second time before a flush (an audio stall at the end of a track) |
| 10 | android: release the native window when closing ASurfaceControl | 11 | `e31609fda86d` | the native window of the video was not released (external display) |
| 11 | demux/ogg: report 48 kHz as the Opus sample rate | 12 | `e94dce30f9c0` | the Opus sample rate was reported as the rate of the original input |
| 12 | scaletempo: handle a NULL block from the resampler | crash | `881294383e44` | a crash when the resampler gives no block |

The patch files are in `patches/vlc/` (`series.txt` has the order). Planned next (phase R3 of the README): the NewStringUTF crash
for invalid strings in libvlcjni (roadmap 6), the NTLMv2 timestamp of libsmb2 (20), a timeout in the SMB access (19), scaletempo2
and later A/V sync fixes (8), FLAC seeks (12), more preparser races, a native event for compressed audio (47).
