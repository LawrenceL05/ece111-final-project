onerror {abort}
set root [file normalize [file join [pwd] ..]]
if {![file isdirectory work]} {vlib work}
vmap work work
vlog -sv [file join $root rtl bitcoin_hash.sv]
vlog -sv [file join $root tb tb_bitcoin_hash.sv]
