// ============================================================
// File    : spi_uvm_pkg.sv
// Project : SPI Master UVM Testbench
// Desc    : Full UVM environment — transaction, driver, monitor,
//           scoreboard, sequences, and tests.
// ============================================================

`ifndef SPI_UVM_PKG_SV
`define SPI_UVM_PKG_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

package spi_uvm_pkg;

    `include "uvm_macros.svh"
    import uvm_pkg::*;

    // ========================================================
    // 1. TRANSACTION
    // ========================================================
    class spi_transaction extends uvm_sequence_item;

        `uvm_object_utils_begin(spi_transaction)
            `uvm_field_int(tx_data, UVM_ALL_ON)
            `uvm_field_int(rx_data, UVM_ALL_ON)
            `uvm_field_int(miso,    UVM_ALL_ON)
        `uvm_object_utils_end

        rand logic [7:0] tx_data;    // data to send
        rand logic [7:0] miso;       // simulated slave response (loopback)
             logic [7:0] rx_data;    // captured from DUT

        function new(string name = "spi_transaction");
            super.new(name);
        endfunction

    endclass : spi_transaction


    // ========================================================
    // 2. SEQUENCER
    // ========================================================
    typedef uvm_sequencer #(spi_transaction) spi_sequencer;


    // ========================================================
    // 3. DRIVER
    //    Drives start + tx_data, loops mosi back to miso
    //    to emulate a loopback slave (no real slave needed).
    // ========================================================
    class spi_driver extends uvm_driver #(spi_transaction);
        `uvm_component_utils(spi_driver)

        virtual spi_if #(8) vif;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db #(virtual spi_if #(8))::get(
                    this, "", "vif", vif))
                `uvm_fatal("NO_VIF", "SPI Driver: vif not found")
        endfunction

        task run_phase(uvm_phase phase);
            spi_transaction tr;
            vif.driver_cb.start   <= 0;
            vif.driver_cb.tx_data <= 0;
            vif.driver_cb.miso    <= 0;
            @(posedge vif.rst_n);
            forever begin
                seq_item_port.get_next_item(tr);
                drive_transaction(tr);
                seq_item_port.item_done();
            end
        endtask

        task drive_transaction(spi_transaction tr);
            // Pulse start for 1 cycle
            @(vif.driver_cb);
            vif.driver_cb.tx_data <= tr.tx_data;
            vif.driver_cb.start   <= 1;
            @(vif.driver_cb);
            vif.driver_cb.start   <= 0;

            // While transaction is active, loop MOSI back to MISO
            // so the scoreboard can verify the loopback
            fork
                begin
                    wait (vif.driver_cb.busy);
                    while (vif.driver_cb.busy) begin
                        @(vif.driver_cb);
                        vif.driver_cb.miso <= vif.driver_cb.mosi;
                    end
                end
            join_none

            // Wait for done
            @(vif.driver_cb iff vif.driver_cb.done);
        endtask

    endclass : spi_driver


    // ========================================================
    // 4. MONITOR
    // ========================================================
    class spi_monitor extends uvm_monitor;
        `uvm_component_utils(spi_monitor)

        virtual spi_if #(8) vif;
        uvm_analysis_port #(spi_transaction) ap;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            ap = new("ap", this);
            if (!uvm_config_db #(virtual spi_if #(8))::get(
                    this, "", "vif", vif))
                `uvm_fatal("NO_VIF", "SPI Monitor: vif not found")
        endfunction

        task run_phase(uvm_phase phase);
            spi_transaction tr;
            @(posedge vif.rst_n);
            forever begin
                // Wait for a complete transaction (done pulse)
                @(vif.monitor_cb iff vif.monitor_cb.done);
                tr = spi_transaction::type_id::create("mon_tr");
                tr.rx_data = vif.monitor_cb.rx_data;
                tr.tx_data = vif.monitor_cb.tx_data;
                ap.write(tr);
            end
        endtask

    endclass : spi_monitor


    // ========================================================
    // 5. SCOREBOARD
    //    In loopback mode tx_data should equal rx_data.
    // ========================================================
    class spi_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(spi_scoreboard)

        uvm_analysis_imp #(spi_transaction, spi_scoreboard) analysis_export;

        // Store expected values pushed by sequences
        logic [7:0] expected_q[$];

        int pass_count;
        int fail_count;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            analysis_export = new("analysis_export", this);
        endfunction

        function void write(spi_transaction tr);
            // In loopback mode MOSI == MISO, so rx_data should match tx_data
            if (tr.rx_data === tr.tx_data) begin
                `uvm_info("SB", $sformatf("PASS  tx=0x%0h rx=0x%0h",
                          tr.tx_data, tr.rx_data), UVM_MEDIUM)
                pass_count++;
            end else begin
                `uvm_error("SB", $sformatf("FAIL  tx=0x%0h rx=0x%0h",
                           tr.tx_data, tr.rx_data))
                fail_count++;
            end
        endfunction

        function void report_phase(uvm_phase phase);
            `uvm_info("SB", $sformatf(
                "=== SPI SCOREBOARD: PASS=%0d  FAIL=%0d ===",
                pass_count, fail_count), UVM_NONE)
        endfunction

    endclass : spi_scoreboard


    // ========================================================
    // 6. ENVIRONMENT
    // ========================================================
    class spi_env extends uvm_env;
        `uvm_component_utils(spi_env)

        spi_sequencer  seqr;
        spi_driver     drv;
        spi_monitor    mon;
        spi_scoreboard sb;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            seqr = spi_sequencer ::type_id::create("seqr", this);
            drv  = spi_driver    ::type_id::create("drv",  this);
            mon  = spi_monitor   ::type_id::create("mon",  this);
            sb   = spi_scoreboard::type_id::create("sb",   this);
        endfunction

        function void connect_phase(uvm_phase phase);
            drv.seq_item_port.connect(seqr.seq_item_export);
            mon.ap.connect(sb.analysis_export);
        endfunction

    endclass : spi_env


    // ========================================================
    // 7. BASE TEST
    // ========================================================
    class spi_base_test extends uvm_test;
        `uvm_component_utils(spi_base_test)

        spi_env env;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = spi_env::type_id::create("env", this);
        endfunction

    endclass : spi_base_test


    // ========================================================
    // 8. SEQUENCES
    // ========================================================

    // ---- 8a. Random data transfer -------------------------
    class spi_random_seq extends uvm_sequence #(spi_transaction);
        `uvm_object_utils(spi_random_seq)

        int unsigned num_transfers = 8;

        function new(string name = "spi_random_seq");
            super.new(name);
        endfunction

        task body();
            spi_transaction tr;
            repeat (num_transfers) begin
                tr = spi_transaction::type_id::create("tr");
                start_item(tr);
                assert(tr.randomize());
                finish_item(tr);
            end
        endtask

    endclass : spi_random_seq


    // ---- 8b. Corner-case: 0x00 and 0xFF -------------------
    class spi_corner_seq extends uvm_sequence #(spi_transaction);
        `uvm_object_utils(spi_corner_seq)

        function new(string name = "spi_corner_seq");
            super.new(name);
        endfunction

        task body();
            spi_transaction tr;
            foreach (logic [7:0] val in '{8'h00, 8'hFF, 8'hAA, 8'h55}) begin
                tr = spi_transaction::type_id::create("tr");
                start_item(tr);
                assert(tr.randomize() with { tx_data == val; });
                finish_item(tr);
            end
        endtask

    endclass : spi_corner_seq


    // ---- 8c. Back-to-back transfers ----------------------
    class spi_backtoback_seq extends uvm_sequence #(spi_transaction);
        `uvm_object_utils(spi_backtoback_seq)

        function new(string name = "spi_backtoback_seq");
            super.new(name);
        endfunction

        task body();
            spi_transaction tr;
            // 16 consecutive transfers with no gap
            repeat (16) begin
                tr = spi_transaction::type_id::create("tr");
                start_item(tr);
                assert(tr.randomize());
                finish_item(tr);
            end
        endtask

    endclass : spi_backtoback_seq


    // ========================================================
    // 9. CONCRETE TESTS
    // ========================================================

    class spi_random_test extends spi_base_test;
        `uvm_component_utils(spi_random_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            spi_random_seq seq = spi_random_seq::type_id::create("seq");
            phase.raise_objection(this);
            seq.start(env.seqr);
            #200;
            phase.drop_objection(this);
        endtask
    endclass : spi_random_test

    class spi_corner_test extends spi_base_test;
        `uvm_component_utils(spi_corner_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            spi_corner_seq seq = spi_corner_seq::type_id::create("seq");
            phase.raise_objection(this);
            seq.start(env.seqr);
            #200;
            phase.drop_objection(this);
        endtask
    endclass : spi_corner_test

    class spi_backtoback_test extends spi_base_test;
        `uvm_component_utils(spi_backtoback_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            spi_backtoback_seq seq = spi_backtoback_seq::type_id::create("seq");
            phase.raise_objection(this);
            seq.start(env.seqr);
            #200;
            phase.drop_objection(this);
        endtask
    endclass : spi_backtoback_test

endpackage : spi_uvm_pkg

`endif
