// ============================================================
// File    : spi_master.sv
// Project : SPI Master Controller
// Author  : Your Name
// Date    : 2025
// Desc    : Parameterized SPI Master (Mode 0 — CPOL=0, CPHA=0).
//           Shifts DATA_WIDTH bits MSB-first. CS is active-low.
//           Clk divider: sclk = clk / (2 * CLK_DIV).
// ============================================================

module spi_master #(
    parameter DATA_WIDTH = 8,
    parameter CLK_DIV    = 4     // sclk period = 2*CLK_DIV system clocks
)(
    input  logic                  clk,
    input  logic                  rst_n,

    // Application interface
    input  logic                  start,        // pulse to begin transfer
    input  logic [DATA_WIDTH-1:0] tx_data,      // data to transmit
    output logic [DATA_WIDTH-1:0] rx_data,      // data received
    output logic                  done,         // single-cycle pulse when done
    output logic                  busy,         // high during transfer

    // SPI bus
    output logic                  sclk,
    output logic                  cs_n,         // active-low chip select
    output logic                  mosi,
    input  logic                  miso
);

    // --------------------------------------------------------
    // Internal state machine
    // --------------------------------------------------------
    typedef enum logic [1:0] {
        IDLE    = 2'b00,
        ACTIVE  = 2'b01,
        DONE_ST = 2'b10
    } state_t;

    state_t state;

    // --------------------------------------------------------
    // Clock divider counter
    // --------------------------------------------------------
    logic [$clog2(CLK_DIV)-1:0] clk_cnt;
    logic                        sclk_edge;   // pulse at each sclk toggle

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clk_cnt   <= '0;
            sclk_edge <= 0;
        end else begin
            sclk_edge <= 0;
            if (state == ACTIVE) begin
                if (clk_cnt == CLK_DIV - 1) begin
                    clk_cnt   <= '0;
                    sclk_edge <= 1;
                end else begin
                    clk_cnt <= clk_cnt + 1'b1;
                end
            end else begin
                clk_cnt <= '0;
            end
        end
    end

    // --------------------------------------------------------
    // Bit counter and shift register
    // --------------------------------------------------------
    logic [$clog2(DATA_WIDTH):0] bit_cnt;
    logic [DATA_WIDTH-1:0]       shift_tx;
    logic [DATA_WIDTH-1:0]       shift_rx;

    // --------------------------------------------------------
    // FSM + datapath
    // --------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= IDLE;
            sclk      <= 0;
            cs_n      <= 1;
            mosi      <= 0;
            rx_data   <= '0;
            shift_tx  <= '0;
            shift_rx  <= '0;
            bit_cnt   <= '0;
            done      <= 0;
            busy      <= 0;
        end else begin
            done <= 0;   // default: done is a one-cycle pulse

            case (state)

                IDLE: begin
                    sclk    <= 0;
                    cs_n    <= 1;
                    if (start) begin
                        shift_tx <= tx_data;
                        bit_cnt  <= DATA_WIDTH;
                        cs_n     <= 0;        // assert chip select
                        busy     <= 1;
                        state    <= ACTIVE;
                    end
                end

                ACTIVE: begin
                    if (sclk_edge) begin
                        if (!sclk) begin
                            // Rising edge — shift out next bit (MSB first)
                            mosi  <= shift_tx[DATA_WIDTH-1];
                            shift_tx <= {shift_tx[DATA_WIDTH-2:0], 1'b0};
                            sclk  <= 1;
                        end else begin
                            // Falling edge — sample MISO
                            shift_rx <= {shift_rx[DATA_WIDTH-2:0], miso};
                            sclk     <= 0;
                            bit_cnt  <= bit_cnt - 1'b1;
                            if (bit_cnt == 1) begin
                                state <= DONE_ST;
                            end
                        end
                    end
                end

                DONE_ST: begin
                    cs_n    <= 1;
                    busy    <= 0;
                    done    <= 1;
                    rx_data <= shift_rx;
                    state   <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule : spi_master
