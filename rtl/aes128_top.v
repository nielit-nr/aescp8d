`timescale 1ns/1ps
// =====================================================================================
// aes128_top : pad-facing top level of the AES-128 chip (SCL 0.8 um, frame3mmx3mm)
//
// Pads (frame3mmx3mm): 12 inputs on SPAD00, rst_n + mode + 10 outputs on ASPAD00 (see syn/chip_top.v):
//   clk, rst_n, din[7:0], ld_data, ld_key, start, mode  ->  dout[7:0], busy, done
//
// The host may be asynchronous to clk. ld_data, ld_key and start are strobes: each
// rising edge (after a 2-flop synchronizer) is one action. din / mode must be stable
// from before the strobe's rising edge until 3 clk cycles after it.
//
//   Load key   : 16 x { din = key byte i;  pulse ld_key  }        (byte 0 first)
//   Load block : 16 x { din = data byte i; pulse ld_data }        (byte 0 first)
//   Run        : mode = 0 (encrypt) / 1 (decrypt), pulse start; wait for done = 1
//   Read       : dout = result byte 0; each ld_data pulse advances to the next byte
//                (and shifts din in, so the next block can be loaded at the same time)
// The key is kept: further blocks need no key reload.
// =====================================================================================
`include "/home/vlsi/OpenLane/designs/prj_1/rtl/aes128_core.v"
module aes128_top (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] din,
    input  wire       ld_data,
    input  wire       ld_key,
    input  wire       start,
    input  wire       mode,
    output wire [7:0] dout,
    output wire       busy,
    output wire       done
);
    // reset: asynchronous assert, synchronous de-assert. The first stage samples rst_n itself
    // (it is 1 whenever the flop is out of reset), so no tie-high cell is needed: the cp8d
    // VDDCON tie cell has no router access pattern and no TIEHI pin in the LVS netlist.
    reg [1:0] rst_sync;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) rst_sync <= 2'b00;
        else        rst_sync <= {rst_sync[0], rst_n};
    wire rst_core_n = rst_sync[1];

    // strobe synchronizers + rising-edge detectors {start, ld_key, ld_data}
    reg [2:0] s1, s2, s3;
    always @(posedge clk or negedge rst_core_n)
        if (!rst_core_n) begin
            s1 <= 3'b000; s2 <= 3'b000; s3 <= 3'b000;
        end else begin
            s1 <= {start, ld_key, ld_data};
            s2 <= s1;
            s3 <= s2;
        end
    wire [2:0] rise = s2 & ~s3;

    aes128_core u_core (
        .clk     (clk),
        .rst_n   (rst_core_n),
        .din     (din),
        .ld_data (rise[0]),
        .ld_key  (rise[1]),
        .start   (rise[2]),
        .mode    (mode),
        .dout    (dout),
        .busy    (busy),
        .done    (done)
    );
endmodule
