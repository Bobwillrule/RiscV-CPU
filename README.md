# RiscV-CPU

A 32-bit single-cycle RISC-V CPU written in SystemVerilog for UBC's CPEN 211 Digital Design course. The CPU implements a subset of RV32I and uses memory-mapped I/O to let a program read the switches and write the LEDs and seven-segment display registers on a DE10-Lite FPGA board.

## CPU design

Each instruction runs in one clock cycle. The controller decodes the instruction, and the datapath handles register reads, immediate generation, ALU operations, memory access, register writeback, and the next program counter. Instruction and data memory each hold 64 words of 32 bits.

| Instruction group | Supported instructions |
| --- | --- |
| Register arithmetic and logic | `add`, `sub`, `slt`, `or`, `and` |
| Immediate arithmetic and logic | `addi`, `slti`, `ori`, `andi` |
| Word load and store | `lw`, `sw` |
| Branch and jump | `beq`, `jal` |

## Memory map

| Byte address | Access | Device |
| --- | --- | --- |
| `0x00000000`–`0x000000FF` | Read/write | 256 bytes of data RAM |
| `0xFF200000` | Write | Red LEDs `LEDR[9:0]` |
| `0xFF200020` | Write | Display register `HEX3HEX0[31:0]` |
| `0xFF200030` | Write | Display register `HEX5HEX4[15:0]` |
| `0xFF200040` | Read | Slide switches `SW[9:0]`, zero-extended to 32 bits |

`KEY[0]` is the active-low reset on the CPU's `top` module. The switch-mirror demo loads the I/O base address `0xFF200000` from data RAM at byte address `0x80`. It then continuously reads the switches and writes the same value to the LEDs and both display registers.

## Project files

| File | Purpose |
| --- | --- |
| `top.sv` | CPU, controller, datapath, memories, and memory-mapped I/O |
| `DE10_LITE_Golden_Top.v` | Terasic board wrapper with DE10-Lite port declarations |
| `top.qpf`, `top.qsf` | Quartus project, source assignments, and FPGA pin assignments |
| `imem.txt`, `dmem.txt` | Hexadecimal initialization images for instruction and data memory |

## Open in Quartus

1. Open `top.qpf` in Quartus Prime Lite 24.1 with MAX 10 device support installed.
2. Keep `imem.txt` and `dmem.txt` next to `top.qpf` so Quartus can load the demo program and its initial data. If you cloned a revision that omits the images, copy them from your local project before building.
3. Before building for the board, instantiate the `top` module inside `DE10_LITE_Golden_Top.v`. Connect `MAX10_CLK1_50`, `KEY`, `SW`, and `LEDR`, and wire the two display registers to the active-low seven-segment outputs `HEX0` through `HEX5`. The current Quartus project selects the Terasic wrapper as its top-level entity, and the wrapper currently contains only the board port declarations.
4. Once the wrapper is wired, run **Processing → Start Compilation**. With the DE10-Lite connected via USB, open **Tools → Programmer**, select the USB-Blaster, load `output_files/top.sof`, check **Program/Configure**, and click **Start**.
5. Press and release `KEY[0]`, then toggle the slide switches. For the switch-mirror demo, each red LED should follow its corresponding switch.

## Simulate the CPU

Use `top` from `top.sv` as the device under test in a SystemVerilog testbench. Run the simulator from the directory containing `imem.txt` and `dmem.txt` so `$readmemh` can resolve both files. Drive `clk`, hold `KEY[0]` low through a rising edge, and then release it. After changing `SW`, allow a few clock cycles for the loop to update `LEDR`, `HEX3HEX0`, and `HEX5HEX4`.
