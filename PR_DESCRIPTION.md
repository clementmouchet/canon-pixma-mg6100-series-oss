# Add IJ Match colour processing and MG6100 print presets for macOS

Some high-quality photo jobs failed when the selected resolution, paper and tray conflicted. Glossy prints could also lose detail in dark areas. This change gives Gutenprint separate quality and resolution controls and selects a Canon print mode for each page.

## What changes

- Plain-paper documents default to long-edge duplex at 600 dpi. Colour and grayscale presets offer both single-sided and double-sided printing. **Fast Black & White** uses only pigment black at 300 dpi on one side.
- Glossy and Glossy II presets use the rear tray and five inks, including photo black and grey. The new document variants appear in apps that hide photo presets, keep the selected sheet size and fit the page inside the printable area.
- **Black & White Photo - High** uses only photo black and grey. **Matte Photo - High** follows Canon’s four-ink mode with cyan, magenta, yellow and photo black.
- **High Quality CD (120 mm)** supports tray G with a standard centre or **Print To Hub**. The filter checks the disc size and tray and masks the centre and outer edge.

## Colour matching

IJ Match uses ink coverage measured from Canon’s MG6100 Linux IJ 3.40 driver. The build validates and compiles the tables under `printing/reference/tables/`. No Canon software is required to build or print. The measurement procedure and comparison results are in `printing/reference/README.md`.

## Upgrade behaviour

Version 5.3.5.28 switches the old single-sided plain-paper default to long-edge duplex once. It preserves short-edge binding, later changes to the duplex default, scanner pairing and ink reporting. Apps that saved older glossy settings may need the preset reselected.

## Verification

- Built the Apple silicon installer with `./build-driver`. The offline tests cover queue upgrades, preset selection, duplex commands, shadow detail, ink channels, both disc masks and rejection of incompatible settings.
- Across 416 validation patches, mean absolute ink coverage differed from Canon’s output by 0.18 percentage points for glossy colour and 0.20 for matte.
- The comparison measures digital ink commands. Physical disc alignment remains unverified. Two-ink grayscale photos can print lighter than Canon’s grayscale mode, which also uses colour inks.
