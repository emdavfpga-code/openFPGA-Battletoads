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

## v1.0.1

| | |
| --- | --- |
| Fitter seed | 4 |
| Worst setup slack | +0.149 ns at 85 °C, +0.013 ns at 0 °C (slow models) |
| Worst hold slack | +0.102 ns |
| ALMs | 15,541 of 18,480 |
| M10K blocks | 288 of 308 |
| `bitstream.rbf_r` SHA-256 | `66ac925f7ad717787b7916e26af65a3d136dd37306e10cd57d10c996a3b7e85e` |

Every constrained path meets setup and hold in all four timing corners. The PSRAM pins are controlled by wait states, and the APF bridge data pins have no published timing, so those are not covered.

## Package

`pkg` is the release ZIP's contents. Pushing a tag such as `v1.0.1` runs `.github/workflows/release.yml`, which checks the package and publishes the ZIP.
