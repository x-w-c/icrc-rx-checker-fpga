# RDMA/RoCE v2 ICRC Vivado Simulation

This example provides a byte-stream CRC-32 engine suitable for an RDMA/RoCE v2
ICRC simulation.

ICRC parameters used here:

- Width: 32 bits
- Normal polynomial: `0x04C11DB7`
- Reflected polynomial used by the RTL: `0xEDB88320`
- Initial value: `0xFFFFFFFF`
- Final operation: bitwise invert

The testbench checks:

- Standard CRC-32 vector `"123456789"` -> `0xCBF43926`
- A RoCE-style invariant packet where example mutable fields are virtualized to
  `0xFF` before CRC calculation
- A single-bit corrupted packet, proving the recalculated ICRC no longer matches

## Run With Vivado Simulator

From this directory:

```tcl
vivado -mode batch -source scripts/run_xsim.tcl
```

Expected log highlights:

```text
standard CRC-32 vector 123456789 passed: ICRC = 0xcbf43926
RoCE-style invariant packet passed: ICRC = 0x78da7686
corruption check passed: original=0x78da7686 corrupted=0x90cde627
All ICRC simulations passed.
```

## Create A Vivado GUI Project

```tcl
vivado -mode batch -source scripts/create_project.tcl
```

Then open `vivado_project/icrc_vivado_sim.xpr` in Vivado and run behavioral
simulation.

## Notes

The RTL module calculates CRC over the bytes it is given. In a complete RoCE v2
packet pipeline, prepare the ICRC byte stream before feeding this module:

- Feed protocol fields in packet/network byte order.
- Include the IB/RoCE fields that participate in ICRC.
- Replace fields that can change in transit with all ones as required by the
  invariant CRC rules, for example hop limit / traffic class / flow label and
  BTH FECN/BECN/reserved-related bits.
- Do not include the ICRC field itself in the generation calculation.

## Build For FPGA

The simulation testbench files under `sim/` are not written into FPGA. They are
only used by Vivado/QuestaSim to verify behavior.

For FPGA synthesis, use these RTL files:

- `rtl/icrc_rx_checker_512.sv`: synthesizable ICRC receive checker core.
- `rtl/icrc_fpga_demo_top.sv`: FPGA demo top module.

The demo top uses only a clock, active-low reset, start button, and 8 LEDs. It
internally sends four packets to the ICRC checker:

- standard CRC32 good packet
- standard CRC32 corrupted packet
- RoCE-style good packet
- RoCE-style corrupted packet

LED meaning:

- `led[0]`: self-test started
- `led[1]`: standard CRC32 good packet passed
- `led[2]`: standard CRC32 corrupted packet detected
- `led[3]`: RoCE-style good packet passed
- `led[4]`: RoCE-style corrupted packet detected
- `led[7]`: all checks passed

Before bitstream generation, copy the constraint template and fill in the real
pin names from your FPGA board:

```powershell
Copy-Item constraints/icrc_fpga_demo_top.xdc.template constraints/icrc_fpga_demo_top.xdc
```

Then edit:

```text
constraints/icrc_fpga_demo_top.xdc
```

Create the FPGA Vivado project:

```powershell
D:\xilinx\2025.1\Vivado\bin\vivado.bat -mode batch -source scripts/create_fpga_project.tcl
```

Open:

```text
vivado_fpga_project/icrc_fpga_demo.xpr
```

Set the top module to:

```text
icrc_fpga_demo_top
```

Run:

```text
Synthesis -> Implementation -> Generate Bitstream
```

If you use a different FPGA part, set `FPGA_PART` before project creation.
Example:

```powershell
$env:FPGA_PART="xc7a35tcpg236-1"
D:\xilinx\2025.1\Vivado\bin\vivado.bat -mode batch -source scripts/create_fpga_project.tcl
```
