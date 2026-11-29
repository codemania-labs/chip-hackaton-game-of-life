# PDN configuration with the IHP SRAM macro (RM_IHPSG13_1P_256x16_c2_bm_bist, the board).
#
# The SRAM's power pins (VDD!, VDDARRAY!, VSS!) are vertical Metal4 columns, while the core PDN
# of the tile is vertical TopMetal1 stripes only (FP_PDN_MULTILAYER = 0), so pdngen's default
# macro grid (TopMetal1 <-> TopMetal2) can't reach them. The "macro" grid below adds Metal5
# stripes over the SRAM and connects Metal4 <-> Metal5 <-> TopMetal1 instead.
#
# Adapted from splinedrive/kianv-sv32-tt-linux-soc (src/pdn_cfg.tcl), itself based on LibreLane's
# scripts/openroad/common/pdn_cfg.tcl (Apache-2.0).

source $::env(SCRIPTS_DIR)/openroad/common/set_global_connections.tcl
set_global_connections

set secondary []
foreach vdd $::env(VDD_NETS) gnd $::env(GND_NETS) {
    if { $vdd != $::env(VDD_NET)} {
        lappend secondary $vdd

        set db_net [[ord::get_db_block] findNet $vdd]
        if {$db_net == "NULL"} {
            set net [odb::dbNet_create [ord::get_db_block] $vdd]
            $net setSpecial
            $net setSigType "POWER"
        }
    }

    if { $gnd != $::env(GND_NET)} {
        lappend secondary $gnd

        set db_net [[ord::get_db_block] findNet $gnd]
        if {$db_net == "NULL"} {
            set net [odb::dbNet_create [ord::get_db_block] $gnd]
            $net setSpecial
            $net setSigType "GROUND"
        }
    }
}

set_voltage_domain -name CORE -power $::env(VDD_NET) -ground $::env(GND_NET) \
    -secondary_power $secondary

# Stdcell grid: single-layer (TopMetal1 vertical stripes only)
define_pdn_grid \
    -name stdcell_grid \
    -starts_with POWER \
    -voltage_domain CORE \
    -pins $::env(PDN_VERTICAL_LAYER)

add_pdn_stripe \
    -grid stdcell_grid \
    -layer $::env(PDN_VERTICAL_LAYER) \
    -width $::env(PDN_VWIDTH) \
    -pitch $::env(PDN_VPITCH) \
    -offset $::env(PDN_VOFFSET) \
    -spacing $::env(PDN_VSPACING) \
    -starts_with POWER -extend_to_core_ring

# Standard cell rails on Metal1
if { $::env(PDN_ENABLE_RAILS) == 1 } {
    add_pdn_stripe \
        -grid stdcell_grid \
        -layer $::env(PDN_RAIL_LAYER) \
        -width $::env(PDN_RAIL_WIDTH) \
        -followpins

    add_pdn_connect \
        -grid stdcell_grid \
        -layers "$::env(PDN_RAIL_LAYER) $::env(PDN_VERTICAL_LAYER)"
}

# SRAM macro grid: connect Metal4 (macro power pins) to TopMetal1 (PDN stripes)
define_pdn_grid \
    -macro \
    -default \
    -name macro \
    -starts_with POWER \
    -halo "$::env(PDN_HORIZONTAL_HALO) $::env(PDN_VERTICAL_HALO)"

add_pdn_stripe \
    -grid macro \
    -layer Metal5 \
    -width 2.81 \
    -pitch 11.24 \
    -offset 2.81 \
    -spacing 2.81 \
    -nets "$::env(VDD_NET) $::env(GND_NET)" \
    -starts_with POWER

add_pdn_connect \
    -grid macro \
    -layers "Metal4 Metal5"

add_pdn_connect \
    -grid macro \
    -layers "Metal5 $::env(PDN_VERTICAL_LAYER)"
