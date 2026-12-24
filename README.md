# Onyx v0.6

Onyx is a dual-engine programmable protocol emulator targeting 60 MHz on IHP SG13 CMOS5L. Each engine fetches 16-bit instructions from its own 256-word SRAM. A JTAG host loads firmware and accesses FIFOs through the memory map in `src/onyx_dual.sv`. The integrated RTL entry point is `src/onyx_top.sv`.

## Simulation

Run `bash test/run_onyx.sh` with Icarus Verilog. Add `+full` to exercise all 256 UART bytes. The default uses generic RAM. To test IHP SRAM, set `SRAM_VERILOG` to a directory containing both `core_behavioral_bm_bist.v` and `RM_IHPSG13_1P_256x16_c2_bm_bist.v`.

The tests cover instruction decoding, parallel shifts, streaming, both engines, UART loopback, SPI mode 0 and I2C address acknowledgment. USB ACK and Manchester tests check fixed digital waveforms only.

## Physical implementation checkpoint

The standalone JTAG top in run `onyx_1798103347` achieved +1.664 ns setup slack and +0.117 ns hold slack at 60 MHz with fallback SDC constraints. Estimated Fmax was 66.65 MHz. Standard cells occupied 222,738 µm² and the SRAM pair occupied 56,254 µm². LVS passed and KLayout reported zero DRC errors. Signoff remains open with four slew violations, four fanout violations and 58,595 Magic DRC markers.

For an existing LibreLane setup, run `python3 src/gds.py /path/to/my_config.json` with PDK_ROOT exported. This helper requires a local onyx_dual configuration with absolute macro paths and both SRAM placements. The Tiny Tapeout template workflows below are separate from this standalone run.

![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/fpga/badge.svg)

# Tiny Tapeout Verilog Project Template

- [Read the documentation for project](docs/info.md)

## What is Tiny Tapeout?

Tiny Tapeout is an educational project that aims to make it easier and cheaper than ever to get your digital and analog designs manufactured on a real chip.

To learn more and get started, visit https://tinytapeout.com.

## Set up your Verilog project

1. Add your Verilog files to the `src` folder.
2. Edit the [info.yaml](info.yaml) and update information about your project, paying special attention to the `source_files` and `top_module` properties. If you are upgrading an existing Tiny Tapeout project, check out our [online info.yaml migration tool](https://tinytapeout.github.io/tt-yaml-upgrade-tool/).
3. Edit [docs/info.md](docs/info.md) and add a description of your project.
4. Adapt the testbench to your design. See [test/README.md](test/README.md) for more information.

The GitHub action will automatically build the ASIC files using [LibreLane](https://www.zerotoasiccourse.com/terminology/librelane/).

## Enable GitHub actions to build the results page

- [Enabling GitHub Pages](https://tinytapeout.com/faq/#my-github-action-is-failing-on-the-pages-part)

## Resources

- [FAQ](https://tinytapeout.com/faq/)
- [Digital design lessons](https://tinytapeout.com/digital_design/)
- [Learn how semiconductors work](https://tinytapeout.com/siliwiz/)
- [Join the community](https://tinytapeout.com/discord)
- [Build your design locally](https://www.tinytapeout.com/guides/local-hardening/)

## What next?

- [Submit your design to the next shuttle](https://app.tinytapeout.com/).
- Edit [this README](README.md) and explain your design, how it works, and how to test it.
- Share your project on your social network of choice:
  - LinkedIn [#tinytapeout](https://www.linkedin.com/search/results/content/?keywords=%23tinytapeout) [@TinyTapeout](https://www.linkedin.com/company/100708654/)
  - Mastodon [#tinytapeout](https://chaos.social/tags/tinytapeout) [@matthewvenn](https://chaos.social/@matthewvenn)
  - X (formerly Twitter) [#tinytapeout](https://twitter.com/hashtag/tinytapeout) [@tinytapeout](https://twitter.com/tinytapeout)
  - Bluesky [@tinytapeout.com](https://bsky.app/profile/tinytapeout.com)
