# MKA Desktop

A Windows player for albums stored as chaptered Matroska audio files. MKA Desktop keeps playback gapless across chapter boundaries and resumes each album where you left it. The Titania edition uses Qt Widgets and the original Rust/libmpv playback core.

## Tube City

The opening view is a live 3D render. Open an album and press Space to play. Double-click the view or press F11 to fill the screen. Escape returns to the window. The player stays over the visualization in both windowed and full screen modes. Ctrl+T toggles the track list. Ctrl+1 toggles all three panels. The docked Album, Tracks and Lyrics backgrounds start at 72% opacity. Text, controls, artwork and detached windows remain opaque. Adjust **File > Settings > Tube City > Panel background opacity** from 45% to 100%. The change is immediate and saved for your next session.

**View > Music camera** is on by default. The tunnel curves and opens with the music. Dense passages accelerate the camera, widen its field of view and wind the light into a spiral. The camera coasts through quieter passages. Motion continues through track changes without jumps. Audio speed and pitch stay unchanged.

**File > Settings > Tube City > Base travel speed** defaults to 3,500 km/h. The camera can range from 0.75 to 4 times this speed. Turn off **View > Music camera** to ease back to fixed speed over six seconds. The camera keeps its orientation as it settles. The choice is saved independently of lighting.

Press **Ctrl+Space** to pause motion while listening. The image stays still until you press it again. **View > Wireframe** (Ctrl+Shift+W) shows the underlying mesh.

**View > Music lights** is on by default. Bass adds warm pulses, percussion lights blue arcs, fills scatter color around the tunnel and sustained notes pick out strands of light. The player estimates these events from the mixed audio, even without a BPM tag or a steady beat. The first lights can take a moment after opening a file, changing chapters or seeking. The camera can follow the music with all three light effects off.

**View > Beat ripples** is on by default. When a chapter carries a BPM tag, the player uses it for initial spacing. Hover over the track for the tagged tempo. As playback progresses, the detector checks overlapping passages every two seconds. New ripples enter the tunnel at the revised spacing. Every fourth ripple is paired. The Album panel shows the local estimate. Quiet passages, unusual meters and half-time rhythms can confuse the detector. With no clear beat the chapter tag supplies a fallback. On untagged tracks the last pace continues for up to 12 seconds. To override timing, tap **Ctrl+B** three or more times. The next track or switching ripples off and on restores automatic timing.

**View > Transition lights** controls a ring that travels from deep in the tube toward the camera. It responds to strong, irregular clusters of attacks. Each wave lasts 3.25 seconds, with at least 25 seconds between automatic starts. To preview a wave, enable transition lights, turn off wireframe and press **Ctrl+L**. Turning off transition lights leaves beat ripples in place. The setting is saved.

## Using MKA Desktop

- Open an album with **File > Open…** (Ctrl+O), **Open recent**, by dropping a local file onto the window, or through Explorer’s **Open with** menu for `.mka` files. For mixes without embedded chapters, the player accepts UTF-8 lists in the player data folder under `chapters/<filename including extension>.<byte count>.txt`. Each row contains an increasing time and title, starting with `00:00:00 First track`. Without a list, the file plays as one continuous track.
- Use Space to play or pause. Click a track or use Ctrl+Left and Ctrl+Right to navigate. The position slider seeks within the current track. Ctrl+Shift+Left and Ctrl+Shift+Right skip by the interval in **File > Settings**.
- The Album pane shows tags and artwork. Cover art can be attached or stored beside the album as a matching image or a file named `cover`, `folder` or `front`. **View > Album notes** (Ctrl+I) opens comments and attached notes.
- The Lyrics pane follows an album-wide `.lrc` sidecar or an embedded text track. ASS karaoke cues highlight timed words or syllables. Untimed lyrics can come from an `.lyrics.txt` sidecar, an attached `lyrics.txt` or a `LYRICS` tag. Use **View > Lyrics** to reopen the pane.
- The status bar shows decoded audio and the negotiated device format. **File > Settings > Playback** includes WASAPI exclusive mode.

The last album opens paused at its saved position. MKA Desktop has its own settings and history. It stores playback history under `%LOCALAPPDATA%\Titania\MKA Desktop` and UI settings under `HKCU\Software\Titania\MKA Desktop`.

## Adding word timings

This PowerShell example uses an existing SubRip track. Run it from the repository. The alignment uses each SubRip cue's start, end, and text to estimate word timings from the audio. The first run downloads Python dependencies and the Whisper model. Review the timing against playback, especially for vocals behind instruments. Lines with unusable alignment retain their original line timing. [Stable-ts alignment](https://github.com/jianfch/stable-ts#alignment)

```powershell
$album = 'G:\MKA\album-with-subtitles.mka'
$work = New-Item -ItemType Directory (Join-Path $env:TEMP ('mka-lyrics-' + [guid]::NewGuid()))
$audio = Join-Path $work 'album.wav'
$srt = Join-Path $work 'lyrics.srt'
$ass = Join-Path $work 'lyrics.ass'
$copy = Join-Path (Get-Location) 'Abbey Road - karaoke.mka'
if (Test-Path -LiteralPath $copy) { throw "Output already exists: $copy" }

& D:\app\ffmpeg\ffmpeg.exe -nostdin -v error -i $album -map 0:a:0 -ac 1 -ar 16000 -c:a pcm_s16le $audio -map 0:s:0 -c:s srt $srt
if ($LASTEXITCODE) { throw 'Audio or lyric extraction failed.' }
uv run --python 3.12 tools/align_lyrics.py $audio $srt $ass
if ($LASTEXITCODE) { throw 'Lyric alignment failed.' }
& D:\app\mkvtoolnix\mkvmerge.exe -o $copy $album --language 0:eng --track-name '0:Karaoke lyrics' --default-track-flag 0:yes $ass
```

Open the new copy in MKA Desktop. The copy includes the original audio and subtitle track alongside the new karaoke track.

## Build and install

Use the pinned [Titania toolchain](../toolchain/README.md) and obtain the LGPL libmpv build documented in [third_party/README.md](third_party/README.md).

```powershell
. D:\titania\toolchain\Enter-Toolchain.ps1
cmake --preset windows-msvc-release
cmake --build --preset windows-msvc-release
ctest --preset windows-msvc-release
.\installer\build.ps1
```

Setup writes `MKADesktopSetup.exe`. It installs per user with the **MKA Desktop** Start shortcut and runs alongside MKA Player. Use the corresponding `windows-msvc-debug` presets for Debug. On a machine without an existing installation, `installer\test.ps1` checks a temporary install and uninstall.

See [architecture](docs/architecture.md) for the code layout and [handoff](HANDOFF.md) for the test corpus and timings.
