// ============================================================
// File    : spi_tb_top.sv
// Project : SPI Master UVM Testbench
// Desc    : Top module: instantiates DUT + interface + bind + UVM.
// ============================================================

`timescale 1ns/1ps
`include "uvm_macros.svh"

import uvm_pkg::*;
import spi_uvm_pkg::*;

module spi_tb_top;

    logic clk;
    logic rst_n;

    initial clk = 0;
    always #5 clk = ~clk;   // 100 MHz

    initial begin
        rst_n = 0;
        repeat (5) @(posedge clk);
        rst_n = 1;
    end

    spi_if #(.DATA_WIDTH(8)) u_if (
        .clk   (clk),
        .rst_n (rst_n)
    );

    spi_master #(
        .DATA_WIDTH (8),
        .CLK_DIV    (4)
    ) u_dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .start   (u_if.start),
        .tx_data (u_if.tx_data),
        .rx_data (u_if.rx_data),
        .done    (u_if.done),
        .busy    (u_if.busy),
        .sclk    (u_if.sclk),
        .cs_n    (u_if.cs_n),
        .mosi    (u_if.mosi),
        .miso    (u_if.miso)
    );

    // Bind SVA checker to DUT
    bind spi_master spi_sva #(
        .DATA_WIDTH (DATA_WIDTH),
        .CLK_DIV    (CLK_DIV)
    ) u_sva (
        .clk     (clk),
        .rst_n   (rst_n),
        .start   (start),
        .tx_data (tx_data),
        .rx_data (rx_data),
        .done    (done),
        .busy    (busy),
        .sclk    (sclk),
        .cs_n    (cs_n),
        .mosi    (mosi),
        .miso    (miso)
    );

    initial begin
        uvm_config_db #(virtual spi_if #(8))::set(
            null, "uvm_test_top.*", "vif", u_if);

        $dumpfile("sim/spi_waves.vcd");
        $dumpvars(0, spi_tb_top);

        run_test("spi_random_test");
    end

endmodule : spi_tb_top
