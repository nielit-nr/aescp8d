// chip_top : AES-128 core in the SCL frame3mmx3mm pad frame (silicon number OS0297)
//
// Behavioural/structural view of the final chip, for chip-level simulation and documentation.
// The physical pads come from frame3mmx3mm.gds (not placed by a tool); the pad <-> port map is the
// single source of truth in klayout/script/padmap.py, the chip LVS netlist is generated from it.
//
//   SPAD00  (12, even pads): bond pad -> series R -> OUT1 -> core input
//   ASPAD00 (12, odd pads) : ESD diodes only, the core net IS the bond-pad net (no buffer, no model)
//   PVDD01 / PVSS01        : left & right side, strapped to the core VDD / VSS rings
//
//   bottom PAD1..7   : dout[0] din[0] dout[1] din[1] dout[2] din[2] dout[3]
//   right  PAD8..12  : din[3] busy start done din[4]
//   top    PAD13..19 : dout[4] din[5] dout[5] din[6] dout[6] din[7] dout[7]
//   left   PAD20..24 : ld_key mode clk rst_n ld_data
module chip_top (
    input  wire       clk,      // PAD22  SPAD00
    input  wire       rst_n,    // PAD23  ASPAD00
    input  wire [7:0] din,      // PAD2,4,6,8,12,14,16,18  SPAD00
    input  wire       ld_data,  // PAD24  SPAD00
    input  wire       ld_key,   // PAD20  SPAD00
    input  wire       start,    // PAD10  SPAD00
    input  wire       mode,     // PAD21  ASPAD00
    output wire [7:0] dout,     // PAD1,3,5,7,13,15,17,19  ASPAD00
    output wire       busy,     // PAD9   ASPAD00
    output wire       done      // PAD11  ASPAD00
);
    wire       c_clk, c_ld_data, c_ld_key, c_start;
    wire [7:0] c_din;

    // ---------------- SPAD00 input pads (PADIN = bond pad, OUT1 = to core) ----------------
    SPAD00 u_pad22 (.PADIN(clk),     .OUT1(c_clk));
    SPAD00 u_pad24 (.PADIN(ld_data), .OUT1(c_ld_data));
    SPAD00 u_pad20 (.PADIN(ld_key),  .OUT1(c_ld_key));
    SPAD00 u_pad10 (.PADIN(start),   .OUT1(c_start));
    SPAD00 u_pad2  (.PADIN(din[0]),  .OUT1(c_din[0]));
    SPAD00 u_pad4  (.PADIN(din[1]),  .OUT1(c_din[1]));
    SPAD00 u_pad6  (.PADIN(din[2]),  .OUT1(c_din[2]));
    SPAD00 u_pad8  (.PADIN(din[3]),  .OUT1(c_din[3]));
    SPAD00 u_pad12 (.PADIN(din[4]),  .OUT1(c_din[4]));
    SPAD00 u_pad14 (.PADIN(din[5]),  .OUT1(c_din[5]));
    SPAD00 u_pad16 (.PADIN(din[6]),  .OUT1(c_din[6]));
    SPAD00 u_pad18 (.PADIN(din[7]),  .OUT1(c_din[7]));

    // ---------------- ASPAD00 pads: direct connection (rst_n, mode, dout, busy, done) ----------------
    aes128_top u_core (
        .clk(c_clk), .rst_n(rst_n), .din(c_din),
        .ld_data(c_ld_data), .ld_key(c_ld_key), .start(c_start), .mode(mode),
        .dout(dout), .busy(busy), .done(done)
    );
endmodule
