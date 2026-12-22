# Building the core

The project targets the Analogue Pocket's Cyclone V 5CEBA4F23C8. The release was built with Quartus Prime Lite 23.1std with Cyclone V support.

From `fpga`, with Quartus on your PATH:

```
quartus_map bt_pocket
quartus_fit bt_pocket
quartus_asm bt_pocket
quartus_sta bt_pocket
```

Then convert the result to the Pocket's bit order:

```
python ../tools/rbf_to_rbf_r.py output_files/bt_pocket.rbf ../pkg/Cores/EmDav.Battletoads/bitstream.rbf_r
```

`quartus_sh --flow compile bt_pocket` also works, but it stamps the build time into the core, so the file will differ from the release.

## v1.0.0

| | |
| --- | --- |
| Fitter seed | 4 |
| Worst setup slack | +0.167 ns at 85 °C, +0.356 ns at 0 °C (slow models) |
| Worst hold slack | +0.086 ns |
| ALMs | 15,551 of 18,480 |
| M10K blocks | 288 of 308 |
| `bitstream.rbf_r` SHA-256 | `85c04964ef67f5d42214bebb6f879b942961b31ecede6779b7260e4809d8749e` |

Every constrained path meets setup and hold in all four timing corners. The PSRAM pins are controlled by wait states, and the APF bridge data pins have no published timing, so those are not covered.

## Package

`pkg` is the release ZIP's contents. Pushing a tag such as `v1.0.0` runs `.github/workflows/release.yml`, which checks the package and publishes the ZIP.
