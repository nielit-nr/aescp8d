`timescale 1ns/1ps
// Top-level testbench for aes128_top (RTL, synthesized or post-route netlist).
// Strobes pass a 2-flop synchronizer + edge detector, so each strobe is held
// high/low for 4 clk cycles and din/mode are held stable around it.
module tb_top;
  reg clk=0, rst_n=0, ld_data=0, ld_key=0, start=0, mode=0; reg [7:0] din=0;
  wire [7:0] dout; wire busy, done;
`ifdef CHIP
  chip_top dut(
`else
  aes128_top dut(
`endif
                .clk(clk),.rst_n(rst_n),.din(din),.ld_data(ld_data),.ld_key(ld_key),
                 .start(start),.mode(mode),.dout(dout),.busy(busy),.done(done));
  always #50 clk = ~clk;                       // 10 MHz
  integer i, errs=0, tests=0;
  // which: 0 = ld_data, 1 = ld_key, 2 = start
  task strobe(input integer which); begin
    @(negedge clk);
    case (which) 0: ld_data=1; 1: ld_key=1; default: start=1; endcase
    repeat(4) @(negedge clk);
    ld_data=0; ld_key=0; start=0;
    repeat(4) @(negedge clk); end endtask
  task ldk(input [127:0] k); begin
    for (i=0;i<16;i=i+1) begin din=k[127-8*i -: 8]; strobe(1); end end endtask
  task run(input [127:0] blk, input m, output [127:0] res); begin
    for (i=0;i<16;i=i+1) begin din=blk[127-8*i -: 8]; strobe(0); end
    mode=m; strobe(2);
    wait(done); repeat(2) @(negedge clk);
    for (i=0;i<16;i=i+1) begin res[127-8*i -: 8]=dout; din=0; strobe(0); end
  end endtask
  task chk(input [127:0] k, input [127:0] p, input [127:0] c); reg [127:0] o; begin
    ldk(k);
    run(p,0,o); tests=tests+1; if (o!==c) begin errs=errs+1; $display("ENC FAIL got %h exp %h",o,c); end else $display("enc ok  %h",o);
    run(c,1,o); tests=tests+1; if (o!==p) begin errs=errs+1; $display("DEC FAIL got %h exp %h",o,p); end else $display("dec ok  %h",o);
  end endtask
  initial begin
    if ($test$plusargs("vcd")) begin $dumpfile("tb_top.vcd"); $dumpvars(0,tb_top); end
    #330 rst_n=1; repeat(4) @(negedge clk);
    chk(128'h000102030405060708090a0b0c0d0e0f,128'h00112233445566778899aabbccddeeff,128'h69c4e0d86a7b0430d8cdb78070b4c55a);
    chk(128'h2b7e151628aed2a6abf7158809cf4f3c,128'h3243f6a8885a308d313198a2e0370734,128'h3925841d02dc09fbdc118597196a0b32);
    if (errs==0) $display("ALL PASS (%0d checks)",tests); else $display("FAILURES: %0d of %0d",errs,tests);
    $finish;
  end
  initial begin #5000000; $display("TIMEOUT"); $finish; end
endmodule
