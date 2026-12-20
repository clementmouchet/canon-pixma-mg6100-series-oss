# MG6100 printing

[Français](README.fr.md)

| Task | Files |
| --- | --- |
| Change the print dialog, presets or media constraints | [Gutenprint PPD generator](gutenprint/print-settings.awk) |
| Translate print options, presets, ink names and filter messages | [CUPS labels and Gutenprint message catalogs](gutenprint/locales/) |
| Change how the filter selects a print mode or sends ink channels | [Gutenprint patches](gutenprint/) and [IJ Match](gutenprint/mg6100-ij.h) |
| Check or reproduce the ink measurements | [Measurement guide](reference/README.md), [chart tool](reference/measure.py) and [CSV tables](reference/tables/) |
| Maintain ink reporting and queue naming | [Ink-level helper and launchd jobs](services/) |
| Verify presets, ink channels, disc masks and queue upgrades | [Offline tests](tests/) |

From the repository root, run `./build-print-driver` to build the print filter and run the offline tests. They use a temporary printer profile and never submit a job. Run `./build-driver` to package the print and scan drivers with the macOS services.
