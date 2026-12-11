# Asynchronous FIFO: RTL to GDSII (SkyWater 130 nm)

A 32 bit, 32 deep asynchronous FIFO written in SystemVerilog and taken through a fully open source flow: simulation (Icarus Verilog), synthesis (Yosys), static timing analysis (OpenSTA), and physical design (OpenROAD) down to a DRC clean GDSII on the `sky130_fd_sc_hd` standard cell library.

---

## 1. What is an asynchronous FIFO?

A FIFO (First In, First Out) buffer returns data in the same order it was written. In an **asynchronous FIFO**, the write side and the read side run on two unrelated clocks (`wclk` and `rclk`) with no fixed phase or frequency relationship.

```
  Write domain (wclk)                          Read domain (rclk)
 ┌──────────────────┐     ┌────────────┐     ┌──────────────────┐
 │  Producer        │ ──► │   FIFO     │ ──► │  Consumer        │
 │  w_en, wdata     │     │   memory   │     │  r_en, rdata     │
 │  wfull ◄──       │     └────────────┘     │  ──► rempty      │
 └──────────────────┘                        └──────────────────┘
```

It is the standard way to move a stream of data safely between two clock domains, for example from a sensor interface running at one rate to a processing block running at another.

## 2. How it helps with Clock Domain Crossing (CDC)

Sending a multi bit value straight from one clock domain to another is unsafe for two reasons:

1. **Metastability.** If a flop samples a signal that changes close to its clock edge, its output can hover between 0 and 1 for an unpredictable time before settling.
2. **Multi bit skew.** If several bits change at once, each bit can arrive at a slightly different time, so the receiving domain may capture a mix of old and new bits, which is a value that never existed.

The async FIFO avoids both problems with a standard recipe (Cummings, SNUG 2002):

| Technique | What it solves |
|---|---|
| **Dual port memory** | Data itself never crosses clock domains through logic. It is written with `wclk` and read with `rclk`, and a pointer only moves once the data is safely stored. |
| **Gray coded pointers** | Between two consecutive values only one bit changes. Even if a synchronizer samples mid transition, it sees either the old or the new pointer, never a garbage value. |
| **Two flop synchronizers** | Each Gray pointer passes through two back to back flops in the destination domain, giving a metastable output time to resolve. |
| **N+1 bit pointers** | One extra MSB lets the logic tell "full" from "empty" when the address bits are equal. |
| **Conservative flags** | Because a pointer is seen late by the other domain, `wfull` and `rempty` can only be pessimistic: the FIFO may look full or empty slightly longer than it truly is, but it can never overflow or underflow. |
| **Reset synchronizers** | Each domain asserts reset asynchronously but releases it synchronously to its own clock. |

**Full and empty detection**

- `rempty` (read domain): the next read Gray pointer equals the synchronized write Gray pointer.
- `wfull` (write domain): the next write Gray pointer equals the synchronized read Gray pointer with its two MSBs inverted.

---

## 3. Design specification

### 3.1 Parameters and interface

| Item | Value |
|---|---|
| Data width (`DATA_WIDTH`) | 32 bits |
| Address width (`ADDR_WIDTH`) | 5 bits |
| Depth | 32 words (2^5) |
| Pointer width | 6 bits (`ADDR_WIDTH + 1`) |
| Write clock (`wclk`) | 100 MHz (10.000 ns) |
| Read clock (`rclk`) | 75 MHz (13.333 ns) |
| Burst length | 120 words |
| Synchronizer depth | 2 flops per pointer bit |
| Reset | Active low, asynchronous assert, synchronous release, one per domain |
| Read behavior | Registered read: `rdata` updates one `rclk` after an accepted `r_en` |
| Memory style | Flop array (no SRAM macro) |

**Burst sizing.** Writing 120 words back to back at 100 MHz takes 1.2 µs, during which the reader drains 120 x 75/100 = 90 words. The FIFO must absorb the difference, 120 - 90 = 30 words, and the depth is rounded up to the next power of two (required for Gray pointers), which gives 32.

**Ports**

| Port | Dir | Width | Domain | Description |
|---|---|---|---|---|
| `wclk` | in | 1 | write | Write clock |
| `wrst_n` | in | 1 | write | Write side reset, active low |
| `w_en` | in | 1 | write | Write enable (ignored while `wfull`) |
| `wdata` | in | 32 | write | Write data |
| `wfull` | out | 1 | write | FIFO full |
| `rclk` | in | 1 | read | Read clock |
| `rrst_n` | in | 1 | read | Read side reset, active low |
| `r_en` | in | 1 | read | Read enable (ignored while `rempty`) |
| `rdata` | out | 32 | read | Read data |
| `rempty` | out | 1 | read | FIFO empty |

### 3.2 Architecture and module hierarchy

![Asynchronous FIFO architecture](docs/async_fifo_architecture.png)

*Block diagram of an asynchronous FIFO. Image source: [vlsiverify.com](https://www.vlsiverify.com). The memory is drawn with 8 locations for illustration, this design has 32.*

Signal names in the diagram map to this design as follows:

| Diagram | RTL |
|---|---|
| `data_in` / `data_out` | `wdata` / `rdata` |
| `full` / `empty` | `wfull` / `rempty` |
| `b_wptr` / `b_rptr` | `waddr` / `raddr` (binary pointer, address bits) |
| `g_wptr` / `g_rptr` | `wgray` / `rgray` |
| `g_wptr_sync` / `g_rptr_sync` | `wgray_sync` / `rgray_sync` |
| Write / read pointer handler | `wptr_full` / `rptr_empty` |

| File | Module | Role |
|---|---|---|
| `rtl/async_fifo.sv` | `async_fifo` | Top level, reset synchronizers, wiring |
| `rtl/fifo_mem.sv` | `fifo_mem` | Dual clock storage array |
| `rtl/wptr_full.sv` | `wptr_full` | Write pointer (binary + Gray) and `wfull` |
| `rtl/rptr_empty.sv` | `rptr_empty` | Read pointer (binary + Gray) and `rempty` |
| `rtl/sync_r2w.sv` | `sync_r2w` | Read Gray pointer into the write domain (2 FF) |
| `rtl/sync_w2r.sv` | `sync_w2r` | Write Gray pointer into the read domain (2 FF) |

### 3.3 Timing constraints (`sta/async_fifo.sdc`)

- `wclk` 10.000 ns and `rclk` 13.333 ns, declared as **asynchronous clock groups**, so the pointer crossings are not timed as synchronous paths.
- Reset ports are false paths (release is handled by the on chip reset synchronizers).
- Clock uncertainty: 0.25 ns setup, 0.10 ns hold. Clock transition: 0.15 ns.
- I/O delays: 40% of the period budget for the outside world. Driving cell `buf_2`, output load 0.05 pF.

---

## 4. Repository structure

```
.
├── docs/                 Architecture diagram
├── rtl/                  SystemVerilog design files
├── tb/                   Self checking testbench (tb_async_fifo.sv)
├── synthesis/            Yosys script, liberty files, gate level models, netlist
├── sta/                  SDC and OpenSTA script and report (pre layout)
└── pd/                   OpenROAD script, DEF to GDS script, results and reports
```

---

## 5. Tools and prerequisites

| Step | Tool |
|---|---|
| Simulation | Icarus Verilog (`iverilog`, `vvp`), GTKWave |
| Synthesis | Yosys |
| Static timing | OpenSTA (`sta`) |
| Physical design | OpenROAD |
| GDS export and viewing | KLayout |
| PDK | SkyWater sky130A, installed with [volare](https://github.com/efabless/volare) |

Ubuntu quick install for the simple tools:

```bash
sudo apt install iverilog gtkwave yosys klayout
```

Install OpenROAD and OpenSTA from their GitHub repositories (or use the OpenROAD flow scripts build). Then install the PDK:

```bash
pip install volare
volare enable --pdk sky130 <open_pdks_commit_hash>   # see the volare README for a hash
```

`pd/pd_openroad.tcl` and `pd/def2gds.py` expect the PDK at `~/.volare/sky130A`. If yours is elsewhere, edit `PDK_DIR` in the Tcl script and `PDK` in the Python script.

---

## 6. How to run the flow

Every step is run from its own folder because the scripts use relative paths.

```bash
git clone https://github.com/ZukoJr/ASYNC_FIFO_RTL2GDSII.git
cd ASYNC_FIFO_RTL2GDSII
```

### Step 1: RTL simulation (Icarus Verilog + GTKWave)

```bash
cd tb
iverilog -g2012 -o sim.vvp \
    ../rtl/async_fifo.sv ../rtl/wptr_full.sv ../rtl/rptr_empty.sv \
    ../rtl/sync_w2r.sv ../rtl/sync_r2w.sv ../rtl/fifo_mem.sv \
    tb_async_fifo.sv
vvp sim.vvp
```

A passing run ends with `*** TEST PASSED ***`.

The testbench is plain SystemVerilog with a queue style reference model, flag safety and liveness checks, directed and random tests, and coverage counters printed at the end.

Useful plusargs:

```bash
vvp sim.vvp +QUICK                        # only the short directed tests (good for waveforms)
vvp sim.vvp +VCD                          # dump async_fifo.vcd
vvp sim.vvp +VCD +QUICK                   # short run with a waveform
vvp sim.vvp +WCLK_MHZ=50 +RCLK_MHZ=200    # try other clock ratios (default 100 / 75)
gtkwave async_fifo.vcd                    # view the waveform
```

### Step 2: Logic synthesis (Yosys, sky130_fd_sc_hd)

```bash
cd ../synthesis
yosys -s synth_orig.ys | tee synth.log
```

The script reads the RTL, flattens the design, maps flops with `dfflibmap`, maps logic with `abc` (target 10 ns), and writes `async_fifo_netlist.v`. The cell statistics are at the end of `synth.log`.

### Step 3 (optional): Gate level simulation

Re-run the same testbench on the synthesized netlist using the zero delay cell models.

```bash
cd ../tb
iverilog -g2012 -o sim_gls.vvp \
    ../synthesis/sky130_models.v ../synthesis/async_fifo_netlist.v \
    tb_async_fifo.sv
vvp sim_gls.vvp +QUICK
```

### Step 4: Pre layout static timing analysis (OpenSTA)

```bash
cd ../sta
sta -no_splash -exit sta_prelayout.tcl | tee sta_prelayout.rpt
```

This checks the synthesized netlist against `async_fifo.sdc` with ideal clocks.

### Step 5: Physical design (OpenROAD)

```bash
cd ../pd
openroad -exit pd_openroad.tcl | tee pd.log
```

The script runs the whole back end in one go:

| Stage | What it does |
|---|---|
| Floorplan | `initialize_floorplan` at 40% utilization, square aspect ratio |
| Power | Tap cells, power grid on met1, met4, met5 |
| Placement | `global_placement`, `place_pins`, routability driven placement |
| Repair | `repair_design` buffers high fanout nets and fixes slew and cap |
| CTS | `clock_tree_synthesis`, then `repair_timing` for setup and hold |
| Routing | `global_route`, `repair_timing`, `detailed_route` |
| Finish | Filler cells, final reports, DEF, netlist, SDC and ODB export |

Outputs: `pd/results/` (`async_fifo.def`, `async_fifo.odb`, `async_fifo_pnr.v`, `async_fifo_pnr.sdc`) and `pd/reports/` (post place, post CTS and final timing, and power).

### Step 6: Export GDSII (KLayout)

```bash
python3 def2gds.py        # or: klayout -zz -r def2gds.py
```

This reads the routed DEF, merges the real standard cell layouts from the sky130 GDS, and writes `pd/results/async_fifo.gds`.

### Step 7: View the layout

```bash
klayout results/async_fifo.gds
# or in the OpenROAD GUI:
openroad -gui
#   then in the Tcl console:  read_db results/async_fifo.odb
```

---

## 7. Results

| Metric | Value |
|---|---|
| Flops (after synthesis) | about 1108 (1056 `dfxtp`, 51 `dfrtp`, 1 `dfstp`) |
| Clock tree sinks | `wclk` 1050, `rclk` 58 |
| Pre layout setup WNS | -10.04 ns (unbuffered high fanout read address nets) |
| After `repair_design` and CTS | Setup WNS 0.00, TNS 0.00 |
| Hold (final report) | Met |
| Detailed route DRC violations | 0 |
| Design area | 49,579 µm² at 46% utilization |
| Total power (tt, 25 C, 1.8 V) | 15.9 mW (default activity) |

<<<<<<< HEAD
=======
### Final layout

![Routed async_fifo layout](docs/layout_klayout.png)

*Final routed layout of `async_fifo` (die boundary, standard cell rows, routing and I/O pins).*

![GDSII in the tinytapeout GDS viewer](docs/layout_gds_viewer.png)

*`async_fifo.gds` opened in the [TinyTapeout GDS viewer](https://gds-viewer.tinytapeout.com).*

>>>>>>> 87ceb33 (Results added)
The pre layout violations came from the read address nets driving the memory read mux with no buffering. Instead of re synthesizing, the OpenROAD flow fixes this with `repair_design` and `repair_timing`.

---

## 8. Notes

- The FIFO memory is built from flops, which is why the design is dominated by sequential cells. For larger depths an SRAM macro would be the better choice.
- Depth must stay a power of two because of the Gray coded pointers.
- The read interface is registered, not first word fall through: after `r_en` is accepted, the data appears on `rdata` on the next `rclk`.

## 9. References

- C. E. Cummings, "Simulation and Synthesis Techniques for Asynchronous FIFO Design," SNUG 2002.
- C. E. Cummings, "Clock Domain Crossing (CDC) Design and Verification Techniques Using SystemVerilog," SNUG 2008.
- [OpenROAD](https://github.com/The-OpenROAD-Project/OpenROAD), [Yosys](https://github.com/YosysHQ/yosys), [SkyWater sky130 PDK](https://github.com/google/skywater-pdk)
