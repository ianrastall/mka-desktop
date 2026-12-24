# A Godot canvas inside a Qt window

A test, not the player. It answers the first open question in `docs/vision.md`: can Godot draw inside the player's window, in time with the song, without harming the player? Yes, as below. The player will be built from what is here, and then this folder can go.

```powershell
pwsh experiments/godot-window/run.ps1
```

## How it works

The canvases are exported as a program of their own, `canvas.exe` with `canvas.pck`. The player starts it with `--wid` and the handle of an empty widget, writes commands to its input and reads answers from its output (`canvases/host.gd` lists them). Nothing goes over the network.

- **Clock.** The player says where the song is four times a second and at every jump or pause. The canvas counts on by itself between.
- **Ahead.** A picture reaches the screen about 73 ms after it is asked for. Within a run this does not change by a millisecond; between runs it was 66 to 79 ms, and 63 ms full screen. The canvas can draw any moment, so the player asks 73 ms ahead and is never a whole frame off.
- **Window.** Godot makes a window that floats over the player. The player turns it into a child of the widget, from a side thread, because each of those calls waits for the canvas.
- **Input.** The child is disabled, so clicks reach the player. Windows joins the input of both programs when one's window goes inside the other's; `AttachThreadInput` takes them apart again.
- **Size.** One new size is asked for at a time, without waiting.
- **End.** When the player goes, even by crashing, the input closes and the canvas closes.

## Measured

GeForce GTX 1660 Ti, screen 3840 x 2160 at 60 Hz, exported canvas, Vulkan, Xanadu, 2026-12-24. Pixels of the real screen were read to see when a picture appears.

| | Inputs joined, as Windows does it | As built here |
| --- | --- | --- |
| Behind the song, on the screen | 77 ms | 7 ms early to 6 ms late; 10 ms early full screen |
| Frame, middle and longest | 16.67 and 31.7 ms | 16.67 and 16.7 ms |
| Player stands still while a canvas starts | 415 ms | 46 ms the first time, 134 to 152 ms after a crash |
| Player stands still when resized while the canvas hangs for 3 s | 2,506 ms | 18 ms |

The left column was measured with the test song and the Godot editor program, the right one with Xanadu and the exported program.

- First picture 1.9 s after the start for Xanadu, 0.75 s of it getting the song ready. A new song in a running canvas needs only that part.
- While the window is being resized the canvas draws about 20 frames a second, and it trails the window by a step or two.
- Direct3D 12 instead of Vulkan: 82 ms to the screen, and a longer start. Vulkan stays.
- The program is 104 MB, about 28 MB compressed in an installer.

## For the player

- Bringing the player to the front still waits for a canvas that hangs, as long as it hangs. The player should end a canvas that has said nothing for a few seconds, from a thread of its own, and start another. The canvas is also busy for up to a second while it gets a long song ready.
- The 73 ms were measured on one screen at 60 Hz. It is about four and a half frames, so expect less on a faster screen. The sound's own delay has to be counted too.
- Nothing here plays sound, and two screens with different scaling were not tried.
