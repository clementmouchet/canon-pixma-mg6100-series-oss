# Canon PIXMA MG6100 Series OSS

[Français](README.fr.md)

A **native macOS printer and scanner driver** for the **Canon PIXMA MG6100 series**, available for **Apple Silicon** and **Intel Macs**. 
Print through the macOS print dialog and scan through Image Capture or Preview. 
The installer bundles the Gutenprint and SANE PIXMA engines and a local AirScan service. 

![](docs/screenshots/printer-info.png)

[Driver website and installation guide](https://clementmouchet.github.io/canon-pixma-mg6100-series-oss/)

## Compatible printers

MG6100, MG6110, MG6120, PIXUS MG6130, MG6140, MG6150, MG6170, MG6180.

## Install

1. Power on the printer. Connect it to the same network as the Mac, or use a USB data cable.
2. Download the installer from [GitHub Releases](https://github.com/clementmouchet/canon-pixma-mg6100-series-oss/releases/latest), open it and authorize installation in macOS Installer. Use `Canon-PIXMA-MG6100-Series-OSS-arm64.pkg` for Apple Silicon or `Canon-PIXMA-MG6100-Series-OSS-x86_64.pkg` for Intel.
3. Use the standard macOS print dialog or [open Image Capture](docs/image-capture.md).

Both installers require macOS 15 Sequoia or later. The scanning service starts at installation and on subsequent boots. If macOS shows a background activity setting for the driver, keep it enabled for scanning. The service publishes the scanner on this Mac’s loopback interface. When the printer and scanner are discoverable during setup, the installer links them into one **Printers & Scanners** entry for that connection.

## Print

Select your Canon printer in the print dialog. The installer adds a queue automatically for each transport when it finds one matching printer. It uses the printer's advertised name when available and **Canon PIXMA MG6100 Series** as the fallback. The driver appends **(WiFi)** or **(USB)** to each native queue's display name.

To add the printer after it is connected, go to **System Settings → Printers & Scanners → Add Printer, Scanner or Fax**. Select the Canon device and keep the name macOS fills from discovery or enter your own. In **Use → Select Software**, choose **Canon PIXMA MG6100 Series OSS**. The connection suffix appears after you add the printer. The **Kind** field includes the names and versions of the bundled open-source components. [Apple's printer setup guide](https://support.apple.com/en-gb/guide/mac-help/mh14004/mac)

For manual Wi-Fi setup, use the **IP** tab. Enter the printer’s address, choose **Line Printer Daemon (LPD)**, and enter `auto` for **Queue**. Choose **Canon PIXMA MG6100 Series OSS** in **Use**. On the printer, find its address in **Setup → Device settings → LAN settings → Confirm LAN settings**. Canon exposes the LPR protocol and LPR service advertising switches in **LAN settings → Other settings**. [Canon MG6100 series manual](https://files.canon-europe.com/files/soft39403/Manual/Canon%20MG6100%20EN.pdf#page=856)

### Print presets

**IJ Match runs automatically** for the document, photo and CD presets. The driver uses ink amounts measured from Canon’s MG6100 Linux driver for each paper and quality setting. It bypasses Gutenprint’s brightness, contrast and saturation controls. [How we measured and tested IJ Match](printing/reference/README.md)

For a **PDF or document on glossy paper**, load the rear tray printable side up and choose the sheet size in the print dialog. Select **Document - Glossy High (IJ Match)** for ordinary glossy paper or **Document - Glossy II High (IJ Match)** for Canon Photo Paper Plus Glossy II. Both print single-sided at 600 dpi with the same five inks as the photo presets and fit the whole page within the printable area.

Plain-paper documents default to **double-sided printing with long-edge binding**. The four plain-paper presets use Standard quality at 600 dpi and select the paper source automatically. Choose your paper size in the print dialog.

| Printing | Colour preset | Grayscale preset |
| --- | --- | --- |
| Double-sided | **Document - Color (Double-Sided)** | **Document - Grayscale (Double-Sided)** |
| Single-sided | **Document - Color (Single-Sided)** | **Document - Grayscale (Single-Sided)** |

For short-edge binding or higher quality, use the **2-Sided Printing** and **Print Quality** controls. The generic **Color**, **Grayscale**, **High Quality Color** and **High Quality Grayscale** presets respect the selected binding. On upgrade the installer switches the previous single-sided plain-paper default to long-edge duplex once. It preserves short-edge binding and later changes to your queue default. An app can remember its own settings.

**Fast Black & White** stays single-sided at 300 dpi. All single-sided grayscale document presets use only the large pigment black tank (PGBK) on plain paper. Two-sided grayscale uses cyan, magenta and yellow alongside PGBK. The smaller dye black tank (BK) does not take over when PGBK is empty. Replace the depleted tank. Print head cleaning can consume other inks. [Canon’s explanation of the two black tanks](https://files.canon-europe.com/files/soft39403/Manual/Canon%20MG6100%20EN.pdf#page=120)

### Photo printing

Load photo paper **printable side up in the rear tray**. Select the native **(WiFi)** or **(USB)** queue, choose the size of the sheet and select a preset. The photo presets print single-sided at 600 × 600 dpi with High quality. They leave page size, scaling and borderless printing under your control. [Canon’s MG6150 photo guide](https://www.manualslib.com/manual/1144166/Canon-Pixma-Mg6150.html?page=77)

| Preset | When to use it |
| --- | --- |
| **Glossy Photo - High (IJ Match)** | Five-ink colour on ordinary glossy photo paper. |
| **Glossy II - High (IJ Match)** | The same colour processing with the feed and media settings for Canon Photo Paper Plus Glossy II. |
| **Black & White Photo - High** | Glossy photos using only the small dye black (BK) and grey (GY) cartridges. |
| **Matte Photo - High** | Colour on matte paper using cyan, magenta, yellow and photo black. |

**Black & White Photo - High** follows Canon’s measured black and grey curves. Canon’s grayscale mode also uses colour inks. This preset keeps cyan, magenta and yellow blank, so some tones may print lighter.

For manual setup choose **Rear tray**, **600 dpi**, **Image Type → Photograph** and one-sided printing. Select **Glossy Photo Paper**, **Photo Paper Plus Glossy II**, **Photo Paper Pro Platinum** or **Photo Paper Plus Semi-gloss**. Under **Glossy Photo Inks**, choose **Color (5 inks)** or **Black and Gray (BK + GY)**. Grayscale input also selects BK and GY on these papers. **Standard** uses six grey dot levels and **High** uses eight. Manual settings that reproduce a preset’s media, quality and colour mode also use IJ Match. Other combinations, such as Standard glossy or Pro Platinum, use Gutenprint’s colour processing.

After upgrading, reselect a glossy preset if your app remembers an older High or Vivid selection. For command-line jobs, use `APPrinterPreset=GlossyIJ` for ordinary glossy paper or `APPrinterPreset=Glossy2IJ` for Glossy II.

**Other Photo Paper** remains available as a manual four-ink setting at 600 dpi. Matte paper, discs and plain paper retain their own modes without GY.

### Printing a CD label

Use **High Quality CD (120 mm)** on a model with Canon disc tray **G** and a 120 mm inkjet-printable disc. Choose **CD - 5 inch** if the app keeps its previous paper size. The preset uses the CD tray, **Printable Disc (Compatible)**, 600 dpi colour and single-sided printing. Mini and custom disc sizes do not produce the required tray G command in this driver.

Centre your artwork on a square page. The driver masks the corners and the centre hole. **CD Hub Size → Normal** leaves an unprinted centre about 43 mm across. Choose **Print To Hub** only for discs coated down to a 16 mm centre. The outer print diameter is about 116 mm.

**Wait for the printer’s load-disc prompt** before opening the inner cover and inserting tray G with the printable side facing up. Follow [Canon’s disc loading instructions](https://www.canon.com.au/support/sims-content?cid=11706EEA3E4545CD94B97E639249ACD2&ctype=ts&pid=267dd18e1503470ca3deafd430dde714). Physical alignment has not been verified.

## Ink levels

In **Print Center**, select your printer and choose **Printer → Printer Info → Supply Levels**. The driver reports the printer’s estimates for all six tanks using the selected connection. To refresh the levels, run the command with `WiFi` or `USB` to select the queue. The status request uses zero sheets. [Apple’s Print Center guide](https://support.apple.com/en-gb/guide/mac-help/mchl33bd189d/mac)

```sh
/Library/Printers/CanonMG6100Series/bin/mg6100series-print-setup --refresh-supplies USB
```

## Scan

In **System Settings → Printers & Scanners**, select the combined printer and scanner entry and click **Open Scanner**. In **Image Capture**, select **Canon PIXMA MG6100 Series (Wi-Fi)** or **Canon PIXMA MG6100 Series (USB)** under **Shared**. Select **Show Details** to set the scan area, resolution, format, and destination. In Preview, use **File → Import from Scanner**.

## USB setup after removing the original Canon driver

If Print Center names the removed `CIJUSBClassDriver2.plugin` when a USB job stalls, restart the Mac to clear the old USB driver match. The MG6100 uses the macOS USB printer backend.

## Languages

macOS selects English or French for Installer and the print dialog. On the website, use **Français** or **English** to switch languages. The [scanner command](docs/scanning.md) and setup tools use the first nonempty setting among `LC_ALL`, `LC_MESSAGES` and `LANG`, then the Mac’s preferred language. Regional French locales use the French translations. Other languages fall back to English.

To preview French help without connecting a device, run `LC_ALL=fr_FR.UTF-8 ./mg6100series-scan --help`.

To add a language, use a two-letter code in place of `fr` and save the files as UTF-8.

| Component | Translation files |
| --- | --- |
| Installer | Copy [fr.lproj](installer/resources/fr.lproj/) and translate the readme and architecture warning. |
| Command-line tools and ink diagnostics | Translate a copy of [en.strings](localization/en.strings) named for the language, as in [fr.strings](localization/fr.strings). Keep keys and format placeholders unchanged. |
| Print dialog and raster filter | Supply both [fr.ppd and fr.po](printing/gutenprint/locales/). Keep CUPS option identifiers, preset IDs and message prefixes unchanged. |
| Website | Copy [en.json](site/locales/en.json) using the language code as the filename. Only keys ending in `_html` accept markup. The matching SVG for the printer’s age is optional. |
| Documentation | Add translated Markdown files such as [README.fr.md](README.fr.md) and link each language to its counterpart. |

Run `./build-site` to check the catalogs and preview the pages under `.build/site/`. The English pages keep their original URLs. The French pages are `index.fr.html` and `guide.fr.html`. Both build scripts use Python 3 and its standard library. The driver build also tests localized labels, queue upgrades, messages and fallback behavior.

## Build and verification

Run `./build-driver` on an Apple Silicon or Intel Mac with the Xcode Command Line Tools and `pkg-config` available, for example through `pkgconf`. The build fetches and checksums the source archives and writes an unsigned package for the build architecture to `.build/`. The [GitHub Actions workflow](.github/workflows/build-driver.yml) builds and checks each installer on a macOS 15 runner of the matching architecture and uploads it with a checksum and matching source archive.

The build runs the [printing tests](printing/README.md) to check queue upgrades and render document, photo and disc presets offline through macOS CUPS. It checks the Canon output for resolution, media, tray, quality and ink channels. Two-page documents verify the default, single-sided overrides and both duplex binding directions. The build also verifies automatic IJ matching and decodes the ink data for a neutral ramp from black to white. These checks do not submit print jobs.

The five-ink mode definitions follow the [MG6100 mode table in Canon’s Linux driver](https://github.com/teast/cnijfilter/blob/b347f02ae186c14f4abf5db9c1e84947156acca6/376/database/cnb_3760.tbl). The [Gutenprint patch](printing/gutenprint/gutenprint-mg6100-gray.patch) implements the grey channel independently. The build does not require or distribute Canon’s driver.

The package uses the [original MG6150 artwork](assets/canon-mg6150.png) for the macOS printer icon and the AirScan scanner thumbnail. The build creates the required `.icns` sizes and scanner PNG from the same artwork.

On an Apple Silicon Mac running macOS 26.7.3, a Canon PIXMA MG6150 completed a one-page print job and produced a valid PNG through Apple’s Image Capture framework over Wi-Fi. The installed queue reports the multifunction capability with the matching AirScan UUID and exposes all six ink levels through CUPS. Hardware verification on an Intel Mac or macOS 15 is pending. USB printing and scanning target the MG6100 series hardware ID `04a9:174a`. Printing uses the macOS CUPS filter interface. Compatibility with macOS 28 is unverified. [Apple’s Rosetta timeline](https://support.apple.com/en-us/102527)

### Publish a release

Set `version` in [build-driver](build-driver) to the four-part installer version and commit the change. Push a new tag with the same version prefixed by `v`. For example, if the current commit builds version `5.3.5.29`, use the following commands.

```sh
git tag v5.3.5.29
git push origin v5.3.5.29
```

GitHub Actions checks that every installer component matches the tag. Once both builds pass, it publishes the two installers, their matching `-Source.tar.gz` archives and a combined `SHA256SUMS.txt`. Branch pushes, pull requests and manual runs only build and verify the artifacts.

## Architecture

```mermaid
flowchart TD
    accTitle: Canon PIXMA MG6100 driver architecture
    accDescr: macOS prints through CUPS and Gutenprint, and scans through AirSane and SANE PIXMA. Both reach the printer over Wi-Fi or USB.

    subgraph mac["macOS"]
        print["Print dialog"] --> cups["CUPS print queue"]
        cups --> gutenprint["Gutenprint raster filter"]
        gutenprint --> backend["CUPS printer backend"]

        scan["Image Capture or Preview"] -->|"eSCL over loopback"| airsane["AirSane"]
        airsane --> pixma["SANE PIXMA backend"]
    end

    backend -->|"Wi-Fi (LPD) or USB"| printer["Canon PIXMA MG6100 series"]
    pixma -->|"Wi-Fi (BJNP) or USB"| printer
```

A `launchd` service starts AirSane and refreshes its scanner list when Bonjour or USB reports a change. During setup, the installer uses the AirScan UUID to link the scanner to the matching CUPS queue.


## License

The project’s integration code uses the [MIT license](LICENSE). See [third-party notices](THIRD-PARTY-NOTICES.md) for the bundled components, their licenses, and how to share the matching source alongside the installer.

## References

- [Gutenprint model list](https://gimp-print.sourceforge.io/p_Supported_Printers.php)
- [SANE device list](https://www.sane-project.org/sane-mfgs.html)
- [AirSane](https://github.com/SimulPiscator/AirSane)
