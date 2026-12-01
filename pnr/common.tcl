set PDK_ROOT "/home/vlsi/my_dtech/Open_Source_SCL_0.8micron_PDK_digital/open_source_scl_cp8d/open_pdks"
set PDK "scl_cp8d"
set DESIGN_DIR "/home/vlsi/OpenLane/designs/prj_1/rtl"
set PROJECT_DIR "/home/vlsi/OpenLane/designs/prj_1"
set DESIGN_NAME "aes128_top"

read_liberty $PDK_ROOT/$PDK/libs.ref/digital_cp8d/lib/cp8d_core_typ.lib

read_lef $PDK_ROOT/$PDK/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef
read_lef $PDK_ROOT/$PDK/libs.ref/digital_cp8d/lef/core_cp8d.lef
read_lef $PDK_ROOT/$PDK/libs.ref/digital_cp8d/lef/pads_cp8d.lef
read_lef $PDK_ROOT/$PDK/libs.ref/digital_cp8d/lef/corner_cp8d.lef
