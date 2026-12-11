import pya, os
PDK  = os.path.expanduser("~/.volare/sky130A")
LIB  = PDK + "/libs.ref/sky130_fd_sc_hd"
TECH = PDK + "/libs.tech/klayout/tech/sky130A.lyt"

tech = pya.Technology()
tech.load(TECH)
opt = tech.load_layout_options
opt.lefdef_config.lef_files = [LIB + "/techlef/sky130_fd_sc_hd__nom.tlef",
                               LIB + "/lef/sky130_fd_sc_hd.lef"]

layout = pya.Layout()
layout.read("results/async_fifo.def", opt)

# merge real standard-cell layouts over the LEF outlines
gopt = pya.LoadLayoutOptions()
gopt.cell_conflict_resolution = pya.LoadLayoutOptions.CellConflictResolution.OverwriteCell
layout.read(LIB + "/gds/sky130_fd_sc_hd.gds", gopt)

top = layout.cell("async_fifo")
sopt = pya.SaveLayoutOptions()
sopt.format = "GDS2"
sopt.select_cell(top.cell_index())   # write only async_fifo and the cells it uses
layout.write("results/async_fifo.gds", sopt)
print("done")

