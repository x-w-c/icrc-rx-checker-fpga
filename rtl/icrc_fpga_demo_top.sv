`timescale 1ns/1ps

module icrc_fpga_demo_top (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start_btn,
    output reg  [7:0] led
);

    typedef enum logic [3:0] {
        ST_IDLE,
        ST_SEND_STD_GOOD,
        ST_WAIT_STD_GOOD,
        ST_SEND_STD_BAD,
        ST_WAIT_STD_BAD,
        ST_SEND_ROCE_GOOD_0,
        ST_SEND_ROCE_GOOD_1,
        ST_WAIT_ROCE_GOOD,
        ST_SEND_ROCE_BAD_0,
        ST_SEND_ROCE_BAD_1,
        ST_WAIT_ROCE_BAD,
        ST_DONE
    } state_t;

    state_t state_q;

    logic         start_meta_q;
    logic         start_sync_q;
    logic         start_prev_q;
    logic         start_pulse;

    logic         s_axis_tvalid;
    logic         s_axis_tready;
    logic [511:0] s_axis_tdata;
    logic [ 63:0] s_axis_tkeep;
    logic         s_axis_tlast;

    logic [31:0] crc_out_w;
    logic        crc_done_w;
    logic        crc_err_w;
    logic [1:0]  packet_sel;
    logic [6:0]  packet_start_index;
    logic [6:0]  packet_valid_bytes;
    logic        packet_is_last;

    icrc_rx_checker_512 dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .s_axis_tvalid   (s_axis_tvalid),
        .s_axis_tready   (s_axis_tready),
        .s_axis_tdata    (s_axis_tdata),
        .s_axis_tkeep    (s_axis_tkeep),
        .s_axis_tlast    (s_axis_tlast),
        .o_crc_out       (crc_out_w),
        .o_crc_calc_done (crc_done_w),
        .o_crc_err       (crc_err_w)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            start_meta_q <= 1'b0;
            start_sync_q <= 1'b0;
            start_prev_q <= 1'b0;
        end else begin
            start_meta_q <= start_btn;
            start_sync_q <= start_meta_q;
            start_prev_q <= start_sync_q;
        end
    end

    assign start_pulse = start_sync_q & ~start_prev_q;

    function automatic logic [7:0] packet_byte(
        input logic [1:0] packet_sel,
        input int unsigned index
    );
        logic [7:0] value;
        begin
            value = 8'h00;

            if (packet_sel == 2'd0 || packet_sel == 2'd1) begin
                case (index)
                    0:  value = 8'h31;
                    1:  value = 8'h32;
                    2:  value = (packet_sel == 2'd1) ? 8'h32 : 8'h33;
                    3:  value = 8'h34;
                    4:  value = 8'h35;
                    5:  value = 8'h36;
                    6:  value = 8'h37;
                    7:  value = 8'h38;
                    8:  value = 8'h39;
                    9:  value = 8'hCB;
                    10: value = 8'hF4;
                    11: value = 8'h39;
                    12: value = 8'h26;
                    default: value = 8'h00;
                endcase
            end else begin
                if (index < 64) begin
                    value = 8'h30 + index[7:0];
                    if (index == 0 || index == 1 || index == 7 || index == 40) begin
                        value = 8'hFF;
                    end
                    if (packet_sel == 2'd3 && index == 23) begin
                        value = value ^ 8'h01;
                    end
                end else begin
                    case (index)
                        64: value = 8'h78;
                        65: value = 8'hDA;
                        66: value = 8'h76;
                        67: value = 8'h86;
                        default: value = 8'h00;
                    endcase
                end
            end

            return value;
        end
    endfunction

    always_comb begin
        packet_sel         = 2'd0;
        packet_start_index = 7'd0;
        packet_valid_bytes = 7'd0;
        packet_is_last     = 1'b0;
        s_axis_tvalid = 1'b0;
        s_axis_tdata  = 512'h0;
        s_axis_tkeep  = 64'h0;
        s_axis_tlast  = 1'b0;

        unique case (state_q)
            ST_SEND_STD_GOOD: begin
                packet_sel         = 2'd0;
                packet_valid_bytes = 7'd13;
                packet_is_last     = 1'b1;
            end

            ST_SEND_STD_BAD: begin
                packet_sel         = 2'd1;
                packet_valid_bytes = 7'd13;
                packet_is_last     = 1'b1;
            end

            ST_SEND_ROCE_GOOD_0: begin
                packet_sel         = 2'd2;
                packet_valid_bytes = 7'd64;
            end

            ST_SEND_ROCE_GOOD_1: begin
                packet_sel         = 2'd2;
                packet_start_index = 7'd64;
                packet_valid_bytes = 7'd4;
                packet_is_last     = 1'b1;
            end

            ST_SEND_ROCE_BAD_0: begin
                packet_sel         = 2'd3;
                packet_valid_bytes = 7'd64;
            end

            ST_SEND_ROCE_BAD_1: begin
                packet_sel         = 2'd3;
                packet_start_index = 7'd64;
                packet_valid_bytes = 7'd4;
                packet_is_last     = 1'b1;
            end

            default: begin
            end
        endcase

        if (packet_valid_bytes != 0) begin
            s_axis_tvalid = 1'b1;
            s_axis_tlast  = packet_is_last;

            for (int i = 0; i < 64; i++) begin
                if (i < packet_valid_bytes) begin
                    s_axis_tdata[i*8 +: 8] = packet_byte(packet_sel, packet_start_index + i);
                    s_axis_tkeep[i]         = 1'b1;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q <= ST_IDLE;
            led     <= 8'h00;
        end else begin
            case (state_q)
                ST_IDLE: begin
                    if (start_pulse) begin
                        led     <= 8'h01;
                        state_q <= ST_SEND_STD_GOOD;
                    end
                end

                ST_SEND_STD_GOOD: begin
                    if (s_axis_tready) begin
                        state_q <= ST_WAIT_STD_GOOD;
                    end
                end

                ST_WAIT_STD_GOOD: begin
                    if (crc_done_w) begin
                        led[1]  <= (crc_out_w == 32'hCBF4_3926) && !crc_err_w;
                        state_q <= ST_SEND_STD_BAD;
                    end
                end

                ST_SEND_STD_BAD: begin
                    if (s_axis_tready) begin
                        state_q <= ST_WAIT_STD_BAD;
                    end
                end

                ST_WAIT_STD_BAD: begin
                    if (crc_done_w) begin
                        led[2]  <= (crc_out_w == 32'h6D83_3292) && crc_err_w;
                        state_q <= ST_SEND_ROCE_GOOD_0;
                    end
                end

                ST_SEND_ROCE_GOOD_0: begin
                    if (s_axis_tready) begin
                        state_q <= ST_SEND_ROCE_GOOD_1;
                    end
                end

                ST_SEND_ROCE_GOOD_1: begin
                    if (s_axis_tready) begin
                        state_q <= ST_WAIT_ROCE_GOOD;
                    end
                end

                ST_WAIT_ROCE_GOOD: begin
                    if (crc_done_w) begin
                        led[3]  <= (crc_out_w == 32'h78DA_7686) && !crc_err_w;
                        state_q <= ST_SEND_ROCE_BAD_0;
                    end
                end

                ST_SEND_ROCE_BAD_0: begin
                    if (s_axis_tready) begin
                        state_q <= ST_SEND_ROCE_BAD_1;
                    end
                end

                ST_SEND_ROCE_BAD_1: begin
                    if (s_axis_tready) begin
                        state_q <= ST_WAIT_ROCE_BAD;
                    end
                end

                ST_WAIT_ROCE_BAD: begin
                    if (crc_done_w) begin
                        led[4]  <= (crc_out_w == 32'h90CD_E627) && crc_err_w;
                        led[7]  <= led[1] && led[2] && led[3] && ((crc_out_w == 32'h90CD_E627) && crc_err_w);
                        state_q <= ST_DONE;
                    end
                end

                ST_DONE: begin
                    if (start_pulse) begin
                        led     <= 8'h01;
                        state_q <= ST_SEND_STD_GOOD;
                    end
                end

                default: begin
                    state_q <= ST_IDLE;
                end
            endcase
        end
    end

endmodule
