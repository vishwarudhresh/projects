# wave.do - decode_in and decode_out signals plus monitored transactions.

add wave -noupdate -divider decode_in
add wave -noupdate /hdl_top/decode_in_bus/clock
add wave -noupdate /hdl_top/decode_in_bus/reset
add wave -noupdate /hdl_top/decode_in_bus/enable_decode
add wave -noupdate -radix hexadecimal /hdl_top/decode_in_bus/npc_in
add wave -noupdate -radix hexadecimal /hdl_top/decode_in_bus/dout

add wave -noupdate -divider decode_out
add wave -noupdate /hdl_top/decode_out_bus/enable_execute
add wave -noupdate -radix binary      /hdl_top/decode_out_bus/E_Control
add wave -noupdate                    /hdl_top/decode_out_bus/Mem_Control
add wave -noupdate -radix binary      /hdl_top/decode_out_bus/W_Control
add wave -noupdate -radix hexadecimal /hdl_top/decode_out_bus/IR
add wave -noupdate -radix hexadecimal /hdl_top/decode_out_bus/npc_out

add wave -noupdate -divider transactions
add wave -noupdate /uvm_root/uvm_test_top/env/decode_in_agt/monitor/decode_in_txn
add wave -noupdate /uvm_root/uvm_test_top/env/decode_out_agt/monitor/decode_out_txn
