`timescale 1ns/1ps

module icrc_rx_checker_512 #(
    parameter logic [31:0] INIT_VALUE = 32'hFFFF_FFFF,
    parameter logic [31:0] POLY_REV   = 32'hEDB8_8320
) (
    input  wire         clk,
    input  wire         rst_n,

    input  wire         s_axis_tvalid,
    output wire         s_axis_tready,
    input  wire [511:0] s_axis_tdata,
    input  wire [ 63:0] s_axis_tkeep,
    input  wire         s_axis_tlast,

    output reg  [ 31:0] o_crc_out,
    output wire         o_crc_calc_done,
    output reg          o_crc_err
);

    logic [31:0] crc_q;
    logic [7:0]  tail_q [0:3];
    logic [2:0]  tail_count_q;
    logic        done_q;
    logic        axis_fire;

    // This checker can accept one 512-bit beat every clock cycle.
    // A real AXI-Stream transfer happens only when tvalid and tready are both 1.
    assign s_axis_tready    = 1'b1;
    assign o_crc_calc_done = done_q;
    assign axis_fire       = s_axis_tvalid && s_axis_tready;

    function automatic logic [31:0] crc32_next_byte(
        input logic [31:0] crc_in,
        input logic [7:0]  data
    );
        logic [31:0] c;
        begin
            c = crc_in ^ {24'h0, data};
            for (int i = 0; i < 8; i++) begin
                if (c[0]) begin
                    c = (c >> 1) ^ POLY_REV;
                end else begin
                    c = c >> 1;
                end
            end
            return c;
        end
    endfunction

    function automatic logic [31:0] pack_network_crc(
        input logic [7:0] b0,
        input logic [7:0] b1,
        input logic [7:0] b2,
        input logic [7:0] b3
    );
        begin
            return {b0, b1, b2, b3};
        end
    endfunction

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            crc_q        <= INIT_VALUE;
            tail_count_q <= 3'd0;
            tail_q[0]    <= 8'h00;
            tail_q[1]    <= 8'h00;
            tail_q[2]    <= 8'h00;
            tail_q[3]    <= 8'h00;
            o_crc_out    <= 32'h0;
            o_crc_err    <= 1'b0;
            done_q       <= 1'b0;
        end else begin
            logic [31:0] crc_n;
            logic [7:0]  tail_n [0:3];
            logic [2:0]  tail_count_n;
            logic [7:0]  cur_byte;
            logic [31:0] calc_crc;
            logic [31:0] rx_crc;

            done_q <= 1'b0;

            crc_n        = crc_q;
            tail_count_n = tail_count_q;
            tail_n[0]    = tail_q[0];
            tail_n[1]    = tail_q[1];
            tail_n[2]    = tail_q[2];
            tail_n[3]    = tail_q[3];

            if (axis_fire) begin
                for (int i = 0; i < 64; i++) begin
                    if (s_axis_tkeep[i]) begin
                        cur_byte = s_axis_tdata[i*8 +: 8];

                        if (tail_count_n < 3'd4) begin
                            tail_n[tail_count_n] = cur_byte;
                            tail_count_n = tail_count_n + 3'd1;
                        end else begin
                            crc_n = crc32_next_byte(crc_n, tail_n[0]);
                            tail_n[0] = tail_n[1];
                            tail_n[1] = tail_n[2];
                            tail_n[2] = tail_n[3];
                            tail_n[3] = cur_byte;
                        end
                    end
                end

                if (s_axis_tlast) begin
                    calc_crc = ~crc_n;
                    o_crc_out <= calc_crc;

                    if (tail_count_n != 3'd4) begin
                        o_crc_err <= 1'b1;
                    end else begin
                        rx_crc = pack_network_crc(tail_n[0], tail_n[1], tail_n[2], tail_n[3]);
                        o_crc_err <= (calc_crc != rx_crc);
                    end

                    crc_q        <= INIT_VALUE;
                    tail_count_q <= 3'd0;
                    tail_q[0]    <= 8'h00;
                    tail_q[1]    <= 8'h00;
                    tail_q[2]    <= 8'h00;
                    tail_q[3]    <= 8'h00;
                    done_q       <= 1'b1;
                end else begin
                    crc_q        <= crc_n;
                    tail_count_q <= tail_count_n;
                    tail_q[0]    <= tail_n[0];
                    tail_q[1]    <= tail_n[1];
                    tail_q[2]    <= tail_n[2];
                    tail_q[3]    <= tail_n[3];
                end
            end
        end
    end

endmodule
