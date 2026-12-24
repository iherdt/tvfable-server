# Programs of others in the Mac app

The menu bar app for macOS carries two programs that are not ours. Each is a separate program
file inside the app (`Contents/Helpers`), with its licence under `Contents/Resources/Licenses`.

| Program | Licence | Source | Built with |
|---|---|---|---|
| FFmpeg 9.0.2 | LGPL 2.1 or later | <https://ffmpeg.org/releases/ffmpeg-9.0.2.tar.xz> | [`build-ffmpeg-macos.sh`](build-ffmpeg-macos.sh) |
| Comskip | GPL 2 | <https://github.com/erikkaashoek/Comskip>, the commit named in `Comskip-BUILD.txt` inside the app | [`build-comskip-macos.sh`](build-comskip-macos.sh) |

FFmpeg is built without its GPL and nonfree parts, and without encoders, because the server only
copies streams. Comskip is built with [argtable3](https://github.com/argtable/argtable3) (BSD)
and with the FFmpeg libraries of the build above.

To build them yourself, download the sources and run the two scripts on a Mac with Xcode; the
head of each script says how. To use your own build, replace the program file inside the app, or
use the command line server, which takes any FFmpeg and Comskip on the computer.
