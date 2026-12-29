# Moheng · 墨衡

[Full three-pet film with audio (27.5 s, 60 fps)](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Demo.mp4) · [Smaller video](./Three-Pets.mp4) · [Application source](https://github.com/aa1098823896-code/Codex-Pets/tree/v1.0.1/Sources)

![Moheng waves, changes gaze and turns around in pixel art and 3D](./Moheng.gif)

The comparisons use the same pose at each instant. On the left, the renderer projects joint anchors onto a 128 × 128 grid and draws original pixel shapes in depth order. On the right, the native 3D renderer draws a mesh. Follow the raised paw across the face, then watch the pendant and tail as the character turns. Gaze is scripted for this repeatable example.

## Reproduce on Apple silicon

From the root of this branch, on macOS 14 or later with the Xcode command line tools installed, run the following commands.

```sh
Tools/compile Examples/Moheng/Compare.swift -o Build/Compare
Build/Compare
open Build/Moheng.gif
```

The exporter writes a five-second, 25 fps GIF and six stills into Build. Its playback rate is independent of the live application's display refresh. The included MP4 is a compact copy of the original demo. The full version lives in the v1.0.1 release.
