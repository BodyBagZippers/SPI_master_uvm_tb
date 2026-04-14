// ============================================================
// File    : spi_sva.sv
// Project : SPI Master Controller
// Desc    : SVA assertions + functional covergroup.
// ============================================================

module spi_sva #(
    parameter DATA_WIDTH = 8,
    parameter CLK_DIV    = 4
)(
    input logic                  clk,
    input logic                  rst_n,
    input logic                  start,
    input logic [DATA_WIDTH-1:0] tx_data,
    input logic [DATA_WIDTH-1:0] rx_data,
    input logic                  done,
    input logic                  busy,
    input logic                  sclk,
    input logic                  cs_n,
    input logic                  mosi,
    input logic                  miso
);

    // --------------------------------------------------------
    // A1 : CS asserted when busy
    //      If busy, cs_n must be de-asserted (active low)
    // --------------------------------------------------------
    property p_cs_when_busy;
        @(posedge clk) disable iff (!rst_n)
        busy |-> !cs_n;
    endproperty
    A_CS_WHEN_BUSY : assert property (p_cs_when_busy)
        else $error("CS_N not asserted while busy");

    // --------------------------------------------------------
    // A2 : No start during active transfer
    //      Caller must wait for done before starting again.
    // --------------------------------------------------------
    property p_no_restart_while_busy;
        @(posedge clk) disable iff (!rst_n)
        (busy && start) |-> 0;
    endproperty
    A_NO_RESTART : assert property (p_no_restart_while_busy)
        else $warning("Start pulsed while busy — ignored by DUT");

    // --------------------------------------------------------
    // A3 : Done is a single-cycle pulse
    // --------------------------------------------------------
    property p_done_pulse;
        @(posedge clk) disable iff (!rst_n)
        done |=> !done;
    endproperty
    A_DONE_PULSE : assert property (p_done_pulse)
        else $error("Done held high for more than one cycle");

    // --------------------------------------------------------
    // A4 : CS de-asserted in IDLE (not busy)
    // --------------------------------------------------------
    property p_cs_idle;
        @(posedge clk) disable iff (!rst_n)
        !busy |-> cs_n;
    endproperty
    A_CS_IDLE : assert property (p_cs_idle)
        else $error("CS_N asserted while not busy — spurious transaction");

    // --------------------------------------------------------
    // A5 : Done implies not busy on the same cycle
    // --------------------------------------------------------
    property p_done_not_busy;
        @(posedge clk) disable iff (!rst_n)
        done |-> !busy;
    endproperty
    A_DONE_NOT_BUSY : assert property (p_done_not_busy)
        else $error("Done and busy both high simultaneously");

    // --------------------------------------------------------
    // Functional Coverage
    // --------------------------------------------------------
    covergroup spi_cg @(posedge clk);

        // Was a transfer ever started?
        cp_start : coverpoint start { bins started = {1}; }

        // Was done ever observed?
        cp_done : coverpoint done { bins completed = {1}; }

        // Back-to-back transfers (done then immediately start next cycle)
        cp_back2back : coverpoint (done) {
            bins back2back = (1 => 1);   // two consecutive dones? rare — just cover start→done
        }

        // tx_data corner values
        cp_tx_data : coverpoint tx_data {
            bins all_zeros  = {8'h00};
            bins all_ones   = {8'hFF};
            bins mid_range  = {[8'h01 : 8'hFE]};
        }

        // rx_data corner values (loopback test)
        cp_rx_data : coverpoint rx_data {
            bins all_zeros  = {8'h00};
            bins all_ones   = {8'hFF};
            bins mid_range  = {[8'h01 : 8'hFE]};
        }

        // busy state coverage
        cp_busy : coverpoint busy {
            bins active = {1};
            bins idle   = {0};
        }

        // Cross tx data range with rx data range (loopback check)
        cx_tx_rx : cross cp_tx_data, cp_rx_data;

    endgroup : spi_cg

    spi_cg cg_inst = new();

endmodule : spi_sva
