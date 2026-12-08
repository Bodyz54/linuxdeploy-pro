# Troubleshooting (Linux Deploy native X11 build)

Start with **Container shell -> Doctor**. It checks root, container path, mounts, X11 socket, Termux apps, GPU, ICD files, battery and space.

| Problem | Cause | Fix |
|---|---|---|
| Start does nothing / "container not installed" | Container was never installed | Menu -> Install, wait for it to finish, then Start |
| Black screen in Termux:X11 | Desktop started before X server was ready | Stop, wait 5 s, Start again. Check Doctor: "X11 socket: ok" |
| `Cannot open display` | termux-x11 loader missing in Termux | In Termux: `pkg install termux-x11-nightly pulseaudio` |
| Black windows (GTK4/libadwaita, Chromium, Qt) | GL under Zink/PanVK | Properties -> X11 -> "Fix black windows" ON (default) |
| No sound | Termux PulseAudio not running | Doctor shows `Termux pulseaudio`; install `pulseaudio` in Termux |
| Gamepad not seen | Plugged in after Start / no input access | Plug in first, Stop/Start; Doctor lists `/dev/input` |
| No internet in container | resolv.conf empty | Container shell -> Fix DNS |
| apt errors "Release file not valid yet" | Wrong phone clock | Fix date/time in Android settings |
| "No space left" | Image/partition full | Clean button; or use a bigger image |
| Wine game crashes at start | Box64 preset too aggressive | Games -> game -> Settings -> preset Stable, DXVK off |
| Wine/Box64 download fails | GitHub rate limit / network drop | Try again later on Wi-Fi, keep screen on |
| Chromium/Firefox won't start on Ubuntu | Ubuntu ships snap versions | Container shell -> Browsers (installs deb builds + safe flags) |
| Scheduled start did not run | Battery optimization killed the app | Android settings -> Apps -> Linux Deploy -> Battery -> Unrestricted |
| Shortcut does nothing | Root not granted | Open the app once and grant su |
| Vulkan test shows `llvmpipe` | ICD not found | Start again (ICD is regenerated each Start); check the PanVK build matches your GPU driver |
| Backup refuses to run | Container is running | Press Stop first |
| Phone gets hot / throttles | Sustained GPU+CPU load | Lower resolution, Stable preset, 30 FPS cap in the game |

Notes
- A Windows 11 VM needs `/dev/kvm`; most phones do not expose it. Wine + Box64 is the fast route for Windows programs.
- The simulated kernel version only changes what programs are told; it does not add kernel features.
