# IJ Match for the MG6100

[Français](README.fr.md)

The filter uses ink amounts measured from the MG6100 Linux IJ 3.40 driver. It selects a table per page using the actual media, resolution, print mode, ink channels and duplex setting. This also covers the generic text and graphics presets, which inherit the current paper and quality. Manual combinations outside the measured modes use Gutenprint’s normal processing.

[mg6100-ij.h](../gutenprint/mg6100-ij.h) passes the [measured ink amounts](tables/) directly to Gutenprint’s dither engine. The presets bypass the generic colour conversion and its brightness, saturation and contrast controls. Building and printing require no Canon software.

## Comparison with Canon’s output

The figures below are absolute differences in **percentage points of nominal ink coverage**. The mean gives every patch and every ink equal weight. The maximum is the largest difference for any ink on one patch. These tests compare digital print commands. Paper, ink, application colour management, drop volumes and dot placement can all change the physical result.

### Colour

The test used 400 random RGB colours and 16 intermediate greys held out of the 8,000-point measurement grid. The file names below omit the `mg6100-` prefix and `.csv` suffix.

| Mode | Table | Inks in file order | Mean | Maximum |
| --- | --- | --- | ---: | ---: |
| Glossy Photo and Glossy II, High | glossy | C M Y BK GY | 0.18 | 4.06 |
| Matte Photo, High | matte | C M Y BK | 0.20 | 3.44 |
| Printable Disc (Compatible), High | disc | C M Y BK | 0.17 | 4.88 |
| Plain, Standard | plain | C M Y PGBK | 0.26 | 2.89 |
| Plain, High | plain-high | C M Y PGBK | 0.20 | 7.89 |
| Plain, two-sided Standard or High | duplex | C M Y PGBK | 0.25 | 3.31 |
| Plain, 300 dpi | fast | C M Y PGBK | 0.72 | 4.21 |
| Plain, two-sided 300 dpi | fast-duplex | C M Y PGBK | 0.73 | 5.12 |

Both glossy papers produced identical reference ink data with different paper and feed commands. The new filter reproduced both complete glossy chart jobs from version 5.3.5.25 byte for byte. The mean glossy difference on a separate 256-step grey ramp was 0.19 points, and on 512 dark samples it was 0.90 points. The earlier High preset in version 5.3.5.24 differed by 10.60 points on the colour test, 10.89 on the ramp and 27.00 on the dark samples.

### Grayscale

Each grey table contains 256 levels from black to white. The comparison checks reproduction of the measured ramp after dithering. It uses the same tones as the calibration.

| Mode | Table | Inks in file order | Mean | Maximum |
| --- | --- | --- | ---: | ---: |
| Fast Black & White | fast-gray | PGBK | 0.24 | 1.95 |
| Grayscale | plain-gray | PGBK | 0.09 | 0.95 |
| High Quality Grayscale | plain-high-gray | PGBK | 0.10 | 1.32 |
| Two-sided Standard or High | duplex-gray | C M Y PGBK | 0.06 | 0.56 |
| Two-sided 300 dpi | fast-duplex-gray | C M Y PGBK | 0.25 | 1.66 |
| Black & White Photo, High | glossy-gray | BK GY only | 0.02 | 0.42 |

**Black & White Photo** keeps only the reference dye black and grey curves to honour the two-cartridge setting. The last row compares those two inks alone. Canon’s glossy grayscale reference also uses cyan, magenta and yellow. Including those three deliberately blank planes gives a mean difference of 6.98 points and a maximum of 32.33. The printed photo may be lighter.

## How the tables work

[measure.py](measure.py) reads the Canon raster commands and expands PackBits. For each ink it decodes the dot levels using the relative weights in Gutenprint 5.3.5’s `canon-inks.h`. It rounds the mean coverage to a value from 0 to 65535.

The colour chart uses 28 × 28 pixel patches. Each RGB axis samples 0, 1, 4, 9, the multiples of 16 through 240, and 255, with blue varying fastest. Tetrahedral interpolation keeps equal RGB inputs on the measured neutral diagonal. The 416 validation patches, 256 greys and 512 dark samples follow the grid. The disc comparison places only these extra patches in two rectangles within the printable ring. The script samples the central 22 × 22 pixels, or 10 × 10 in the scaled 300 dpi CUPS output.

Grey bands measure 512 × 12 pixels in the 600 dpi reference and 256 × 6 at 300 dpi. The script samples the middle 512 × 8 or 256 × 4 in the scaled output. The filter interpolates between adjacent levels for 16-bit input. The build tests also check that the CMY planes are blank for monochrome photos and verify both normal and printable disc hubs.

## Reproduce offline

Use Python 3 from the project root. Only regeneration requires the separately obtained [Canon Linux driver](https://sg.canon/en/support/0100302002). The measurements used [this source snapshot](https://github.com/teast/cnijfilter/tree/b347f02ae186c14f4abf5db9c1e84947156acca6) with model 376 and the 64-bit libraries in an isolated Linux x86-64 container without network or printer access. Capture the filter’s standard output without scaling the PPM. Use the default gamma and colour adjustments.

```sh
tool=printing/reference/measure.py
python3 "$tool" chart chart.ppm
python3 "$tool" chart --ramp ramp.ppm
python3 "$tool" chart --ramp --dpi 300 fast.ppm
for paper in glossypaper glossygold matte; do
    cifmg6100 --papersize 4X6 --imageres 600 --paperload asf \
        --media "$paper" --quality 2 --renderintent photo < chart.ppm > "$paper.esc"
    python3 "$tool" extract "$paper.esc" "$paper.csv"
done
cmp glossypaper.csv printing/reference/tables/mg6100-glossy.csv
cmp glossygold.csv printing/reference/tables/mg6100-glossy.csv
cmp matte.csv printing/reference/tables/mg6100-matte.csv

cifmg6100 --papersize a4 --imageres 600 --media plain --quality 3 < chart.ppm > plain.esc
python3 "$tool" extract plain.esc plain.csv
cmp plain.csv printing/reference/tables/mg6100-plain.csv
```

For plain paper, use quality 2 for High, 3 for Standard, or 4 with `--imageres 300` for Fast. Use the same colour PPM at either resolution. Add `--duplex` for two-sided printing. The two 600 dpi duplex settings produced identical measurements with distinct quality codes.

For greys, add `--grayscale`, feed `ramp.ppm` at 600 dpi or `fast.ppm` at 300 dpi, and use `extract --ramp`. For the glossy two-ink table, use the glossy paper command with `--grayscale` and retain columns 4 and 5 with `cut -d, -f4,5`.

The Linux command-line menu omits disc printing. For the disc reference only, use a separate build of the open-source front end. Immediately before `CNCL_SetParam` in `bjfilter.c`, set `CnclData.MediaType = 1031` (DISC1), `CnclData.MediaSupply = 1026` and `CnclData.PaperSize = 1086`. Run it with `--papersize a4 --imageres 600 --media matte --quality 2 --renderintent photo` to pass the full rectangular chart to the disc conversion. Confirm the output contains `ESC (c 30 0c 03`, `ESC (l 3a 12 00` and CMYk at 5/5/4/4 levels before extracting. This unmasked test stream is for measurement only. Never send it to a printer.

On macOS, render the same samples through the staged PPD and filter without an application colour transform.

```sh
driver="$PWD/.build/comparison"
./build-print-driver --stage "$driver"
export PPD="$driver/Canon-MG6100-Series-OSS.ppd"
export STP_DATA_PATH="$driver/share/gutenprint/5.3/xml"
for preset in GlossyIJ Glossy2IJ MattePhoto DocumentColorSimplex; do
    case "$preset" in
        Glossy*) ref=glossypaper ;;
        MattePhoto) ref=matte ;;
        DocumentColorSimplex) ref=plain ;;
    esac
    python3 "$tool" raster "$PPD" --preset "$preset" |
        "$driver/bin/rastertogutenprint.5.3" 1 build Chart 1 \
        "media=w288h432 APPrinterPreset=$preset" > "$preset.esc" 2> "$preset.log"
    python3 "$tool" compare "$ref.esc" "$preset.esc"
done
```

Use `--preset CDHigh` without a `media=` override for discs. Generic document presets now default to two-sided printing. For a single-sided comparison, pass `--simplex` to the raster generator and `Duplex=None` to the filter. For 300 dpi, pass `--dpi 300` and `Resolution=300dpi` respectively. Use `compare --ramp` for grayscale, including the multi-ink duplex and glossy ramps.
