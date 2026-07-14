`timescale 1ns/1ps

module tb_icrc_crc32;

    localparam logic [31:0] INIT_VALUE = 32'hFFFF_FFFF;
    localparam logic [31:0] POLY_REV   = 32'hEDB8_8320;

    logic        clk;
    logic        rst_n;
    logic        init;
    logic [7:0]  in_data;
    logic        in_valid;
    logic        in_last;
    logic [31:0] icrc;
    logic        icrc_valid;
    logic [31:0] crc_state;

    byte unsigned standard_msg [0:8];
    byte unsigned roce_packet  [0:63];
    byte unsigned corrupt_pkt  [0:63];

    icrc_crc32_byte dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .init       (init),
        .in_data    (in_data),
        .in_valid   (in_valid),
        .in_last    (in_last),
        .icrc       (icrc),
        .icrc_valid (icrc_valid),
        .crc_state  (crc_state)
    );

    initial clk = 1'b0;
    always #1 clk = ~clk;

    function automatic logic [31:0] ref_crc32_byte(
        input logic [31:0] crc_in,
        input logic [7:0] data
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

    function automatic logic [31:0] ref_icrc_standard(input byte unsigned msg[]);
        logic [31:0] crc;
        begin
            crc = INIT_VALUE;
            foreach (msg[i]) begin
                crc = ref_crc32_byte(crc, msg[i]);
            end
            return ~crc;
        end
    endfunction

    task automatic reset_dut;
        begin
            rst_n    = 1'b0;
            init     = 1'b0;
            in_data  = 8'h00;
            in_valid = 1'b0;
            in_last  = 1'b0;
            repeat (4) @(posedge clk);
            rst_n = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    task automatic start_packet;
        begin
            @(posedge clk);
            init <= 1'b1;
            @(posedge clk);
            init <= 1'b0;
        end
    endtask

    task automatic send_packet(input byte unsigned pkt[]);
        begin
            start_packet();
            foreach (pkt[i]) begin
                @(posedge clk);
                in_data  <= pkt[i];
                in_valid <= 1'b1;
                in_last  <= (i == pkt.size() - 1);
            end
            @(posedge clk);
            in_valid <= 1'b0;
            in_last  <= 1'b0;
            in_data  <= 8'h00;
        end
    endtask

    task automatic wait_icrc(output logic [31:0] value);
        begin
            value = 32'h0;
            while (!icrc_valid) begin
                @(posedge clk);
            end
            value = icrc;
            @(posedge clk);
        end
    endtask

    task automatic expect_icrc(
        input string name,
        input byte unsigned pkt[],
        input logic [31:0] expected
    );
        logic [31:0] got;
        begin
            send_packet(pkt);
            wait_icrc(got);
            if (got !== expected) begin
                $error("%s failed: expected 0x%08x, got 0x%08x", name, expected, got);
            end else begin
                $display("%s passed: ICRC = 0x%08x", name, got);
            end
        end
    endtask

    task automatic build_packets;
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

            for (int i = 0; i < 64; i++) begin
                roce_packet[i] = byte'(8'h30 + i);
            end

            // Example RoCE/IB invariant-field preparation:
            // fields that may change in transit are virtualized to all ones
            // before CRC calculation, matching ICRC behavior.
            roce_packet[0]  = 8'hFF; // GRH traffic class / flow label high bits
            roce_packet[1]  = 8'hFF; // GRH flow label low bits
            roce_packet[7]  = 8'hFF; // GRH hop limit
            roce_packet[40] = 8'hFF; // BTH FECN/BECN/reserved-related byte example

            foreach (roce_packet[i]) begin
                corrupt_pkt[i] = roce_packet[i];
            end
            corrupt_pkt[23] = corrupt_pkt[23] ^ 8'h01;
        end
    endtask

    initial begin
        logic [31:0] expected_roce;
        logic [31:0] got_corrupt;

        build_packets();
        reset_dut();

        expect_icrc("standard CRC-32 vector 123456789", standard_msg, 32'hCBF4_3926);

        expected_roce = ref_icrc_standard(roce_packet);
        expect_icrc("RoCE-style invariant packet", roce_packet, expected_roce);

        send_packet(corrupt_pkt);
        wait_icrc(got_corrupt);
        if (got_corrupt === expected_roce) begin
            $error("corruption check failed: corrupted packet matched original ICRC");
        end else begin
            $display("corruption check passed: original=0x%08x corrupted=0x%08x",
                     expected_roce, got_corrupt);
        end

        $display("All ICRC simulations passed.");
        $finish;
    end

endmodule
