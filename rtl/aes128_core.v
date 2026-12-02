`timescale 1ns/1ps
// =====================================================================================
// aes128_core : byte-serial AES-128 encryption / decryption (FIPS-197)
//
// Area-oriented architecture for a 2-metal 0.8 um process:
//   * state and key are 16-byte shift registers (byte i = AES byte i, column-major);
//     byte 0 is the head, new bytes enter at byte 15.
//   * one shared S-box (aes_sbox: composite-field inverter, forward or inverse) used by
//     SubBytes / InvSubBytes and the key schedule.
//   * round keys are computed on the fly. Encryption runs the schedule forward and then
//     backward again; decryption runs it forward to K10 and back to K0 during the rounds.
//     The key register therefore always holds K0 again when the core is idle, so blocks
//     can be processed back to back with one key load.
//   * ShiftRows / InvShiftRows: one-cycle byte permutation; MixColumns / InvMixColumns:
//     one column per cycle on bytes 0..3, followed by 4 rotate cycles.
//
// Interface (all single-cycle pulses, synchronous to clk):
//   ld_data : state <= {state[15:1], din}  (16 pulses load a block, byte 0 first).
//             dout always shows state byte 0, so the same pulses read a result
//             out while the next block is shifted in.
//   ld_key  : key   <= {key[15:1], din}    (16 pulses, byte 0 first)
//   start   : start an operation, mode = 0 encrypt, 1 decrypt (sampled with start)
//   busy    : operation in progress (ld_* and start are ignored while busy)
//   done    : set when an operation finishes, cleared by start / ld_data / ld_key
// Latency: 1166 clock cycles per block encrypt, 1186 decrypt.
// =====================================================================================
`include "/home/vlsi/OpenLane/designs/prj_1/rtl/aes_sbox.v"
module aes128_core (
    input  wire       clk,
    input  wire       rst_n,      // asynchronous assert, synchronous de-assert (see top)
    input  wire [7:0] din,
    input  wire       ld_data,
    input  wire       ld_key,
    input  wire       start,
    input  wire       mode,
    output wire [7:0] dout,
    output wire       busy,
    output reg        done
);
    // ---------------- phase encoding ----------------
    localparam [2:0] P_IDLE = 3'd0,
                     P_SUB  = 3'd1,   // 16 cycles: (Inv)SubBytes + AddRoundKey
                     P_SR   = 3'd2,   //  1 cycle : ShiftRows (3 cycles = InvShiftRows)
                     P_MC   = 3'd3,   // 20 cycles: (Inv)MixColumns
                     P_KF   = 3'd4,   // 16 cycles: key schedule forward  K(r-1) -> K(r)
                     P_KR   = 3'd5,   // 64 cycles: key schedule backward K(r) -> K(r-1)
                     P_ARK  = 3'd6;   // 16 cycles: AddRoundKey only

    reg  [2:0]   phase;
    reg  [5:0]   cnt;
    reg  [3:0]   rnd;
    reg          dec;
    reg  [127:0] st;          // state, byte i = st[8*i +: 8]
    reg  [127:0] ky;          // key,   byte i = ky[8*i +: 8]

    // ---------------- GF(2^8) helpers ----------------
    function [7:0] xtime(input [7:0] a);
        xtime = {a[6:0], 1'b0} ^ (a[7] ? 8'h1b : 8'h00);
    endfunction
    // round constant: in both KF (K(r-1)->K(r)) and KR (K(r)->K(r-1)) phases rc = Rcon[rnd]
    function [7:0] rcon_of(input [3:0] r);
        case (r)
        4'd1: rcon_of = 8'h01;  4'd2: rcon_of = 8'h02;  4'd3:  rcon_of = 8'h04;
        4'd4: rcon_of = 8'h08;  4'd5: rcon_of = 8'h10;  4'd6:  rcon_of = 8'h20;
        4'd7: rcon_of = 8'h40;  4'd8: rcon_of = 8'h80;  4'd9:  rcon_of = 8'h1b;
        default: rcon_of = 8'h36;
        endcase
    endfunction

    // ---------------- byte views ----------------
    wire [7:0] s0  = st[7:0];
    wire [7:0] k0  = ky[7:0];
    wire [7:0] k9  = ky[79:72];
    wire [7:0] k12 = ky[103:96];
    wire [7:0] k13 = ky[111:104];

    wire [3:0] j      = cnt[3:0];         // byte index of the key byte at the head
    wire       kphase = (phase == P_KF) || (phase == P_KR);

    // ---------------- shared S-box ----------------
    wire [7:0] ktap   = (j[1:0] == 2'd3) ? k9 : k13;  // RotWord(w3) byte for key byte j (j<4)
    wire [7:0] sb_in  = kphase ? ktap : (s0 ^ (k0 & {8{~dec}}));
    wire       sb_inv = dec && (phase == P_SUB);
    wire [7:0] sb_out;
    aes_sbox u_sbox (.x(sb_in), .inv(sb_inv), .y(sb_out));

    // ---------------- key schedule byte ----------------
    wire [7:0] rc      = rcon_of(rnd);
    wire [7:0] k_col0  = k0 ^ sb_out ^ ((j == 4'd0) ? rc : 8'h00);
    wire [7:0] k_new   = (j[3:2] == 2'd0) ? k_col0 : (k0 ^ k12);
    // backward schedule: 4 rotations, updating column 3, 2, 1, 0 in turn
    wire       kr_act  = (j[3:2] == ~cnt[5:4]);
    wire [7:0] k_in    = (phase == P_KF || kr_act) ? k_new : k0;

    // ---------------- state byte for SUB / ARK passes ----------------
    wire [7:0] sub_byte = (phase == P_ARK) ? (s0 ^ k0) : (sb_out ^ (k0 & {8{dec}}));

    // ---------------- ShiftRows ----------------
    // InvShiftRows = ShiftRows applied 3 times (P_SR lasts 3 cycles when decrypting),
    // so no separate InvShiftRows permutation / mux is needed.
    wire [127:0] st_sr;
    genvar r, c;
    generate
        for (c = 0; c < 4; c = c + 1) begin : g_c
            for (r = 0; r < 4; r = r + 1) begin : g_r
                assign st_sr [8*(r+4*c) +: 8] = st[8*(r + 4*((c + r) % 4))     +: 8];
            end
        end
    endgenerate

    // ---------------- MixColumns / InvMixColumns on bytes 0..3 ----------------
    // InvMixColumns = MixColumns o P, P: a0^=u, a2^=u, a1^=v, a3^=v,
    // u = 4*(a0^a2), v = 4*(a1^a3)
    wire [7:0] a0 = st[7:0], a1 = st[15:8], a2 = st[23:16], a3 = st[31:24];
    wire [7:0] u  = xtime(xtime(a0 ^ a2)) & {8{dec}};
    wire [7:0] v  = xtime(xtime(a1 ^ a3)) & {8{dec}};
    wire [7:0] b0 = a0 ^ u;
    wire [7:0] b1 = a1 ^ v;
    wire [7:0] b2 = a2 ^ u;
    wire [7:0] b3 = a3 ^ v;
    wire [7:0] t  = b0 ^ b1 ^ b2 ^ b3;
    wire [31:0] mc_col = { b3 ^ t ^ xtime(b3 ^ b0),
                           b2 ^ t ^ xtime(b2 ^ b3),
                           b1 ^ t ^ xtime(b1 ^ b2),
                           b0 ^ t ^ xtime(b0 ^ b1) };
    wire mc_now = (cnt == 6'd0) || (cnt == 6'd5) || (cnt == 6'd10) || (cnt == 6'd15);

    // ---------------- control ----------------
    wire idle  = (phase == P_IDLE);
    assign busy = !idle;
    assign dout = s0;

    wire last16 = (cnt[3:0] == 4'd15);
    wire last_mc = (cnt == 6'd19);
    wire last_kr = (cnt == 6'd63);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phase <= P_IDLE;
            cnt   <= 6'd0;
            rnd   <= 4'd0;
            dec   <= 1'b0;
            done  <= 1'b0;
        end else begin
            cnt <= cnt + 6'd1;
            case (phase)
            P_IDLE: begin
                cnt <= 6'd0;
                if (ld_data || ld_key) done <= 1'b0;
                if (start) begin
                    done  <= 1'b0;
                    dec   <= mode;
                    rnd   <= 4'd1;
                    phase <= mode ? P_KF : P_SUB;
                end
            end
            P_SUB: if (last16) begin
                cnt <= 6'd0;
                if (!dec)              phase <= P_SR;
                else if (rnd != 4'd1)  phase <= P_MC;
                else begin             phase <= P_IDLE; done <= 1'b1; end
            end
            P_SR: if (!dec || cnt[1]) begin     // 1 cycle encrypt, 3 cycles decrypt
                cnt <= 6'd0;
                if (dec)               phase <= P_SUB;
                else if (rnd != 4'd10) phase <= P_MC;
                else                   phase <= P_KF;
            end
            P_MC: if (last_mc) begin
                cnt <= 6'd0;
                if (dec) begin phase <= P_KR; rnd <= rnd - 4'd1; end
                else           phase <= P_KF;
            end
            P_KF: if (last16) begin
                cnt  <= 6'd0;
                if (rnd == 4'd10)      phase <= P_ARK;
                else begin
                    rnd   <= rnd + 4'd1;
                    phase <= dec ? P_KF : P_SUB;
                end
            end
            P_ARK: if (last16) begin
                cnt   <= 6'd0;
                phase <= P_KR;
            end
            P_KR: if (last_kr) begin
                cnt  <= 6'd0;
                if (dec)               phase <= P_SR;
                else if (rnd == 4'd1) begin phase <= P_IDLE; done <= 1'b1; end
                else                   rnd <= rnd - 4'd1;
            end
            default: phase <= P_IDLE;
            endcase
        end
    end

    // ---------------- datapath registers (no reset) ----------------
    always @(posedge clk) begin
        case (phase)
        P_IDLE: if (ld_data && !start) st <= {din, st[127:8]};
        P_SUB, P_ARK: st <= {sub_byte, st[127:8]};
        P_SR:   st <= st_sr;
        P_MC:   if (mc_now) st[31:0] <= mc_col;
                else        st <= {s0, st[127:8]};
        default: ;
        endcase
    end

    always @(posedge clk) begin
        case (phase)
        P_IDLE: if (ld_key && !start) ky <= {din, ky[127:8]};
        P_SUB, P_ARK: ky <= {k0, ky[127:8]};
        P_KF, P_KR:   ky <= {k_in, ky[127:8]};
        default: ;
        endcase
    end
endmodule
