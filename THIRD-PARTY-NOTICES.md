# License and third-party notices

The [MIT license](LICENSE) covers the project's independent integration code, scripts, documentation, and artwork. The installer also aggregates separately licensed upstream components. The upstream notices and source headers govern those components and the resulting upstream binaries. The AirSane patches under `scanner/` are distributed with AirSane under GPL-3.0-or-later. The SANE patches follow the GPL-2.0-or-later license and SANE linking exception in the patched source. The Gutenprint patches and `mg6100-ij.h` under `printing/gutenprint/` are distributed with Gutenprint under GPL-2.0-or-later. [MIT license text](https://opensource.org/license/mit) · [GNU license compatibility guidance](https://www.gnu.org/licenses/gpl-faq.html#CompatibleLicenses)

The [IJ Match ink measurements](printing/reference/README.md) were generated from synthetic test prints rendered offline. The installer includes no Canon executable, database or ICC profile.

| Bundled software | Version | License terms |
| --- | --- | --- |
| [Gutenprint](https://sourceforge.net/projects/gimp-print/files/gutenprint-5.3/5.3.5/) | 5.3.5 | GPL-2.0-or-later |
| [SANE Backends and scanimage](https://gitlab.com/sane-project/backends/-/tree/1.4.0) | 1.4.0 | GPL-2.0-or-later. The applicable backend headers grant the SANE linking exception. |
| [AirSane](https://github.com/SimulPiscator/AirSane/tree/v0.4.16) | 0.4.16 | GPL-3.0-or-later |
| [libusb](https://github.com/libusb/libusb/tree/v1.0.30) | 1.0.30 | LGPL-2.1-or-later |
| [libjpeg-turbo](https://github.com/libjpeg-turbo/libjpeg-turbo/tree/3.2.1) | 3.2.1 | Independent JPEG Group and BSD-style licenses, as described in its `LICENSE.md` |
| [libpng](https://github.com/pnggroup/libpng/tree/v1.6.59) | 1.6.59 | PNG Reference Library License, as described in its `LICENSE` |

This software is based in part on the work of the Independent JPEG Group.

The installed driver includes upstream license texts under `/Library/Printers/CanonMG6100Series/share/`. It uses the Apple CUPS library supplied by macOS. CMake is an optional build-time bootstrap tool.

For binary distribution, provide the matching source archive alongside the installer. The source archive contains the exact upstream sources, patches, build scripts, and installation instructions. These sources allow recipients to rebuild the scanner executables against a modified copy of statically linked libusb. [GNU GPL corresponding-source terms](https://www.gnu.org/licenses/gpl-3.0.html#section6) · [GNU LGPL static-linking guidance](https://www.gnu.org/licenses/gpl-faq.html#LGPLStaticVsDynamic)
