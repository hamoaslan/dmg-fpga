# dmg-fpga

This is a work-in-progress project to recreate the original Game Boy (DMG) in hardware using an FPGA and VHDL.

## Target

- Board: Digilent Zybo Z7-20
- Tool: Vivado 2023.1

## Project structure

```
dmg-fpga/
├── hdlsrc/            VHDL sources
│   ├── gb_core.vhd       top level, connects CPU and bus
│   ├── cpu.vhd           SM83 CPU: FETCH/EXEC state machine, registers
│   ├── cpu_decode.vhd    opcode → instruction pattern
│   ├── alu.vhd           8-bit ALU, flags (Z, N, H, C)
│   ├── gb_pkg.vhd        shared types and constants (patterns, ALU ops)
│   ├── meta_sync.vhd     synchronizer for asynchronous inputs
│   └── registerfile.vhd  (currently unused)
├── testbench/         simulation testbenches (tb_alu, tb_cpu, tb_cpudecode, tb_bootrom)
├── constraints/       gb.xdc – pins and timing
├── ip/clk_wiz_0/      Clocking Wizard IP (system clock)
├── project_dmg.tcl    script that recreates the Vivado project
├── REBUILD.tcl        wrapper to run project_dmg.tcl from any directory
└── project_dmg/       generated Vivado project
```

## Rebuild the project

1. Open Vivado (no project needed).
2. Select **Tools → Run Tcl Script…**
3. Choose `dmg-fpga/REBUILD.tcl`.

The script recreates the Vivado project in `dmg-fpga/project_dmg/`.