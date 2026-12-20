# Command-line diagnostics for the scanner

[Français](scanning.fr.md)

Use the [combined driver and Image Capture](image-capture.md) for regular scanning. The tools below exercise SANE directly during development or troubleshooting.

The command uses `scanimage` from the installed package or the architecture-specific build under `.build/scanner-build/`. It can also use Homebrew's `sane-backends` or a `scanimage` on your `PATH`. SANE identifies the MG6150 as part of the MG6100 series and documents USB scanning up to 2400 dpi. [SANE device list](https://www.sane-project.org/sane-mfgs.html)

For a standalone SANE installation, run `brew install sane-backends`. To check its architecture, run `file -L "$(command -v scanimage)"`. It should report `arm64` on Apple Silicon or `x86_64` on an Intel Mac. [Homebrew formula](https://formulae.brew.sh/formula/sane-backends)

## Scan over Wi-Fi

Turn on the printer and connect it to the same local network as the Mac. Find its IPv4 address in the printer's LAN settings or your router. Replace `192.168.1.50` with that address, then place a page on the flatbed and run these commands from the project directory.

```sh
./mg6100series-scan --host 192.168.1.50 --list
./mg6100series-scan --host 192.168.1.50 scan.png
open scan.png
```

The Wi-Fi path uses Canon BJNP on port 8612. A test with an MG6150 produced a 638 × 877 grayscale PNG at 75 dpi. Use `./mg6100series-scan --list` to try automatic discovery. [SANE PIXMA network documentation](https://www.sane-project.org/man/sane-pixma.5.html)

## Scan over USB

Connect the printer to the Mac with a USB data cable and turn it on. The device ID should start with `pixma:04A9174A`. A direct SANE test on an MG6150 returned a 75 × 75 grayscale PNG at 75 dpi.

```sh
./mg6100series-scan --usb --list
./mg6100series-scan --usb --dpi 300 --mode gray scan.tiff
open scan.tiff
```

For a graphical USB workflow, NAPS2 has an Apple Silicon installer and a bundled SANE driver. In its device picker, choose **SANE Driver**. [NAPS2 macOS guide](https://www.naps2.com/mac-scanning)

## Options and diagnostics

- Omit `--dpi` and `--mode` for 300 dpi color. Accepted resolutions are 75, 150, 300, 600, 1200, and 2400 dpi. The filename selects PNG, TIFF, or JPEG.
- Give each scan a new filename. The command writes the complete image before publishing it and preserves an existing destination. Save on a volume that supports hard links, such as your Mac's internal APFS storage.
- If discovery lists more than one connection, use `--usb`, `--host`, or `--device` with an ID printed by `--list`.
- For Wi-Fi discovery details, run `SANE_DEBUG_BJNP=5 ./mg6100series-scan --host 192.168.1.50 --list`. Check that the address matches the printer and that other devices on the network can reach it. If macOS denied local network access, allow your terminal app under **System Settings → Privacy & Security → Local Network**.
- For USB discovery details, run `SANE_DEBUG_PIXMA=5 ./mg6100series-scan --usb --list`. Check the cable and close any other app using the scanner before trying again.

Each invocation uses a temporary SANE configuration and runs as your regular user.
