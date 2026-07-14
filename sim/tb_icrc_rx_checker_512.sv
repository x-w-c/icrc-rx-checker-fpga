`timescale 1ns/1ps

module tb_icrc_rx_checker_512;

    localparam logic [31:0] INIT_VALUE = 32'hFFFF_FFFF;
    localparam logic [31:0] POLY_REV   = 32'hEDB8_8320;

    logic         clk;
    logic         rst_n;
    logic         s_axis_tvalid;
    // AXI-Stream handshake: a beat is accepted on a rising clock edge only
    // when s_axis_tvalid and s_axis_tready are both high.
    logic         s_axis_tready;
    logic [511:0] s_axis_tdata;
    logic [ 63:0] s_axis_tkeep;
    logic         s_axis_tlast;
    logic [ 31:0] o_crc_out;
    logic         o_crc_calc_done;
    logic         o_crc_err;

    byte unsigned crc32_good [0:12];
    byte unsigned crc32_bad  [0:12];
    byte unsigned roce_good  [0:67];
    byte unsigned roce_bad   [0:67];

    icrc_rx_checker_512 dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .s_axis_tvalid   (s_axis_tvalid),
        .s_axis_tready   (s_axis_tready),
        .s_axis_tdata    (s_axis_tdata),
        .s_axis_tkeep    (s_axis_tkeep),
        .s_axis_tlast    (s_axis_tlast),
        .o_crc_out       (o_crc_out),
        .o_crc_calc_done (o_crc_calc_done),
        .o_crc_err       (o_crc_err)
    );

    initial clk = 1'b0;
    always #1 clk = ~clk;

    task automatic reset_dut;
        begin
            rst_n         = 1'b0;
            s_axis_tvalid = 1'b0;
            s_axis_tdata  = 512'h0;
            s_axis_tkeep  = 64'h0;
            s_axis_tlast  = 1'b0;
            repeat (4) @(posedge clk);
            rst_n = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    task automatic send_packet(input byte unsigned pkt[]);
        int idx;
        int lane;
        logic [511:0] beat_data;
        logic [ 63:0] beat_keep;
        begin
            idx = 0;
            while (idx < pkt.size()) begin
                beat_data = 512'h0;
                beat_keep = 64'h0;

                for (lane = 0; lane < 64; lane++) begin
                    if ((idx + lane) < pkt.size()) begin
                        beat_data[lane*8 +: 8] = pkt[idx + lane];
                        beat_keep[lane]         = 1'b1;
                    end
                end

                s_axis_tvalid <= 1'b1;
                s_axis_tdata  <= beat_data;
                s_axis_tkeep  <= beat_keep;
                s_axis_tlast  <= ((pkt.size() - idx) <= 64);

                // Hold this beat stable until the DUT accepts it.
                @(posedge clk);
                while (!s_axis_tready) begin
                    @(posedge clk);
                end

                idx = idx + 64;
            end

            @(posedge clk);
            s_axis_tvalid <= 1'b0;
            s_axis_tdata  <= 512'h0;
            s_axis_tkeep  <= 64'h0;
            s_axis_tlast  <= 1'b0;
        end
    endtask

    task automatic wait_done(output logic [31:0] crc, output logic err);
        begin
            while (!o_crc_calc_done) begin
                @(posedge clk);
            end
            crc = o_crc_out;
            err = o_crc_err;
            @(posedge clk);
        end
    endtask

    task automatic expect_packet(
        input string name,
        input byte unsigned pkt[],
        input logic [31:0] expected_crc,
        input logic expected_err
    );
        logic [31:0] got_crc;
        logic got_err;
        begin
            send_packet(pkt);
            wait_done(got_crc, got_err);

            if ((got_crc !== expected_crc) || (got_err !== expected_err)) begin
                $error("%s failed: crc expected=0x%08x got=0x%08x err expected=%0d got=%0d",
                       name, expected_crc, got_crc, expected_err, got_err);
            end else begin
                $display("%s passed: crc=0x%08x err=%0d", name, got_crc, got_err);
            end
        end
    endtask

    task automatic build_packets;
        byte unsigned standard_msg [0:8];
        byte unsigned roce_payload [0:63];
        begin
            standard_msg[0] = "1";
            standard_msg[1] = "2";
            standard_msg[2] = "3";
            standard_msg[3] = "4";
            standard_msg[4] = "5";
            standard_msg[5] = "6";
            standard_msg[6] = "7";
            standard_msg[7] = "8";
            standard_msg[8] = "9";

            for (int i = 0; i < 9; i++) begin
                crc32_good[i] = standard_msg[i];
                crc32_bad[i]  = standard_msg[i];
            end
            crc32_good[9]  = 8'hCB;
            crc32_good[10] = 8'hF4;
            crc32_good[11] = 8'h39;
            crc32_good[12] = 8'h26;
            foreach (crc32_good[i]) begin
                crc32_bad[i] = crc32_good[i];
            end
            crc32_bad[2] = crc32_bad[2] ^ 8'h01;

            for (int i = 0; i < 64; i++) begin
                roce_payload[i] = byte'(8'h30 + i);
            end
            roce_payload[0]  = 8'hFF;
            roce_payload[1]  = 8'hFF;
            roce_payload[7]  = 8'hFF;
            roce_payload[40] = 8'hFF;

            for (int i = 0; i < 64; i++) begin
                roce_good[i] = roce_payload[i];
                roce_bad[i]  = roce_payload[i];
            end
            roce_good[64] = 8'h78;
            roce_good[65] = 8'hDA;
            roce_good[66] = 8'h76;
            roce_good[67] = 8'h86;
            foreach (roce_good[i]) begin
                roce_bad[i] = roce_good[i];
            end
            roce_bad[23] = roce_bad[23] ^ 8'h01;
        end
    endtask

    initial begin
        build_packets();
        reset_dut();

        expect_packet("CRC32 receive good packet", crc32_good, 32'hCBF4_3926, 1'b0);
        expect_packet("CRC32 receive corrupted packet", crc32_bad, 32'h6D83_3292, 1'b1);
        expect_packet("RoCE-style receive good packet", roce_good, 32'h78DA_7686, 1'b0);
        expect_packet("RoCE-style receive corrupted packet", roce_bad, 32'h90CD_E627, 1'b1);

        $display("All 512-bit ICRC receive checker simulations passed.");
        $finish;
    end

endmodule
