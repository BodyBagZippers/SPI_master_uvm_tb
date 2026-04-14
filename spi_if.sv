// ============================================================
// File    : spi_if.sv
// Desc    : Interface for the SPI master DUT.
// ============================================================

interface spi_if #(parameter DATA_WIDTH = 8)(
    input logic clk,
    input logic rst_n
);

    logic                  start;
    logic [DATA_WIDTH-1:0] tx_data;
    logic [DATA_WIDTH-1:0] rx_data;
    logic                  done;
    logic                  busy;
    logic                  sclk;
    logic                  cs_n;
    logic                  mosi;
    logic                  miso;

    clocking driver_cb @(posedge clk);
        default input #1 output #1;
        output start;
        output tx_data;
        output miso;
        input  rx_data;
        input  done;
        input  busy;
        input  sclk;
        input  cs_n;
        input  mosi;
    endclocking

    clocking monitor_cb @(posedge clk);
        default input #1;
        input start;
        input tx_data;
        input rx_data;
        input done;
        input busy;
        input sclk;
        input cs_n;
        input mosi;
        input miso;
    endclocking

    modport DRIVER  (clocking driver_cb,  input clk, input rst_n);
    modport MONITOR (clocking monitor_cb, input clk, input rst_n);

endinterface : spi_if
