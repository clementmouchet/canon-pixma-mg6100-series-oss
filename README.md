# Canon PIXMA MG6100 Series OSS

A **native macOS printer and scanner driver** for the **Canon PIXMA MG6100 series**, available for **Apple Silicon** and **Intel Macs**. 
Print through the macOS print dialog and scan through Image Capture or Preview. 
The installer bundles the Gutenprint and SANE PIXMA engines and a local AirScan service. 

![](docs/screenshots/printer-info.png)

[Driver website and installation guide](https://clementmouchet.github.io/canon-pixma-mg6100-series-oss/)

## Compatible printers

MG6100, MG6110, MG6120, PIXUS MG6130, MG6140, MG6150, MG6170, MG6180.

## Install

1. Power on the printer. Connect it to the same network as the Mac, or use a USB data cable.
2. Open the installer for your Mac and authorize installation in macOS Installer. Use `Canon-PIXMA-MG6100-Series-OSS-arm64.pkg` for Apple Silicon or `Canon-PIXMA-MG6100-Series-OSS-x86_64.pkg` for Intel.
3. Use the standard macOS print dialog or [open Image Capture](docs/image-capture.md).

Both installers require macOS 15 Sequoia or later. The scanning service starts at installation and on subsequent boots. If macOS shows a background activity setting for the driver, keep it enabled for scanning. The service publishes the scanner on this Mac’s loopback interface. When the printer and scanner are discoverable during setup, the installer links them into one **Printers & Scanners** entry for that connection.

## Print

Select your Canon printer in the print dialog. The installer adds a queue automatically for each transport when it finds one matching printer. It uses the printer's advertised name when available and **Canon PIXMA MG6100 Series** as the fallback. The driver appends **(WiFi)** or **(USB)** to each native queue's display name.

To add the printer after it is connected, go to **System Settings → Printers & Scanners → Add Printer, Scanner or Fax**. Select the Canon device and keep the name macOS fills from discovery or enter your own. In **Use → Select Software**, choose **Canon PIXMA MG6100 Series OSS**. The connection suffix appears after you add the printer. The **Kind** field includes the names and versions of the bundled open-source components. [Apple's printer setup guide](https://support.apple.com/en-gb/guide/mac-help/mh14004/mac)

For manual Wi-Fi setup, use the **IP** tab. Enter the printer’s address, choose **Line Printer Daemon (LPD)**, and enter `auto` for **Queue**. Choose **Canon PIXMA MG6100 Series OSS** in **Use**. On the printer, find its address in **Setup → Device settings → LAN settings → Confirm LAN settings**. Canon exposes the LPR protocol and LPR service advertising switches in **LAN settings → Other settings**. [Canon MG6100 series manual](https://files.canon-europe.com/files/soft39403/Manual/Canon%20MG6100%20EN.pdf#page=856)

## Ink levels

In **Print Center**, select your printer and choose **Printer → Printer Info → Supply Levels**. The driver reports the printer’s estimates for all six tanks using the selected connection. To refresh the levels, run the command with `WiFi` or `USB` to select the queue. The status request uses zero sheets. [Apple’s Print Center guide](https://support.apple.com/en-gb/guide/mac-help/mchl33bd189d/mac)

```sh
/Library/Printers/CanonMG6100Series/bin/mg6100series-print-setup --refresh-supplies USB
```

## Scan

In **System Settings → Printers & Scanners**, select the combined printer and scanner entry and click **Open Scanner**. In **Image Capture**, select **Canon PIXMA MG6100 Series (Wi-Fi)** or **Canon PIXMA MG6100 Series (USB)** under **Shared**. Select **Show Details** to set the scan area, resolution, format, and destination. In Preview, use **File → Import from Scanner**.

## USB setup after removing the original Canon driver

If Print Center names the removed `CIJUSBClassDriver2.plugin` when a USB job stalls, restart the Mac to clear the old USB driver match. The MG6100 uses the macOS USB printer backend.

## Build and verification

Run `./build-driver` on an Apple Silicon or Intel Mac with the Xcode Command Line Tools and `pkg-config` available, for example through `pkgconf`. The build fetches and checksums the source archives and writes an unsigned package for the build architecture to `.build/`. The [GitHub Actions workflow](.github/workflows/build-driver.yml) builds and checks each installer on a macOS 15 runner of the matching architecture and uploads it with a checksum and matching source archive.

The package uses the [original MG6150 artwork](assets/canon-mg6150.png) for the macOS printer icon and the AirScan scanner thumbnail. The build creates the required `.icns` sizes and scanner PNG from the same artwork.

On an Apple Silicon Mac running macOS 26.7.3, a Canon PIXMA MG6150 completed a one-page print job and produced a valid PNG through Apple’s Image Capture framework over Wi-Fi. The installed queue reports the multifunction capability with the matching AirScan UUID and exposes all six ink levels through CUPS. Hardware verification on an Intel Mac or macOS 15 is pending. USB printing and scanning target the MG6100 series hardware ID `04a9:174a`. Printing uses the macOS CUPS filter interface. Compatibility with macOS 28 is unverified. [Apple’s Rosetta timeline](https://support.apple.com/en-us/102527)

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
