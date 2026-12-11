// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Other functions between the Controller of the peer and the Target of the DUT.
//
// Ported from cfg_slow, cfg_targ_reset, cfg_ctrl_abt and cfg_prn_autocmd of the pre-DV test
// bench; `test` selects:
// - slow: an SDR Private Write of 508 bytes at each of the speeds SDR0 to SDR4.
// - targ_reset: the Controller sends Target Reset patterns, after RSTACT, and the Target reports
//   them as bus events.
// - ctrl_abt: a two-phase Private Read that the Target NACKs until it has data, then a Private
//   Write. The pre-DV test does not abort the commands yet, and does not check the responses.
// - prn_autocmd: the Target sends a Pending Read Notification while the Controller polls the bus.
//   The pre-DV test does not check the outcome yet.
class i3c_peer_misc_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_peer_misc_vseq)

  string test = "slow";

  function new(string name = "");
    super.new(name);
    needs_peer = 1'b1;
    void'($value$plusargs("peer_misc=%0s", test));
  endfunction

  protected task slow();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    // The Target has static address 0x34 only.
    wr(targ, "TARG_ADDR_0", 32'h0000_8034);
    wr(targ, "TARG_ENABLE", 32'h1);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    // One retry after a NACK, while the Target comes out of reset.
    wr_dat(0, 32'h2034_0000);
    for (int unsigned mode = 0; mode < 5; mode++) begin
      bit [31:0] data[$];
      // Private Write of 508 bytes at speed SDR<mode>.
      wr_cmd(32'hc000_0028 | (mode << 26), 32'h01fc_0000);
      get_rand_words(data, 'h1fc / 4);
      wr_port(ctrl, "XFER_DATA_PORT", data);
      wait_for(targ, "TARG_BUF_STATUS_LEVEL", 32'hfff, 'h1fc / 4, 3_000_000);
      chk_port(targ, "RX_DATA_PORT", data);
    end
  endtask

  protected task targ_reset();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_0", 32'h801b_0000);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    chk(targ, "TARG_CONTROL", 32'h1);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr_dat(0, 32'h001b_0000);
    wait_ns(52_000);
    // Direct RSTACT (0x9a) with defining byte 0x01, Peripheral Reset.
    wr_cmd(32'hc280_cd01, 32'h0000_0001);
    // Activate the reset detector, with Peripheral and Whole Target resets enabled, and report the
    // Target Reset patterns as bus events.
    wr(targ, "RESET_DET_CONTROL", 32'h0030_0001);
    wr(targ, "TARG_ASYNC_EVT_CONTROL", 32'h80);
    wait_for(targ, "RESET_DET_STATUS", 32'h1, 32'h1, 60_000);
    // A Target Reset pattern from the idle bus.
    wr_cmd(32'h0000_043f, 32'h0);
    wait_ns(12_800);
    // Deactivate and activate the detector again.
    wr(targ, "RESET_DET_CONTROL", 32'h0030_0000);
    wait_for(targ, "RESET_DET_STATUS", 32'h1, 32'h0, 60_000);
    wr(targ, "RESET_DET_CONTROL", 32'h0030_0001);
    wait_for(targ, "RESET_DET_STATUS", 32'h1, 32'h1, 60_000);
    // Direct RSTACT with defining byte 0x02, Whole Target Reset, which also has to reach the AON
    // domain before the pattern.
    wr_cmd(32'hc280_cd01, 32'h0000_0002);
    wait_ns(25_000);
    wr_cmd(32'h0000_043f, 32'h0);
    wait_ns(12_800);
    // Two bus events.
    chk(targ, "TARG_QUEUE_STATUS_LEVEL", 32'h0002_0000);
    // The pre-DV test reads the events without checking them.
    repeat (3) begin
      bit [31:0] evt;
      rd(targ, "ASYNC_QUEUE", evt);
    end
  endtask

  protected task ctrl_abt();
    bit [31:0] data[$];
    enable_targ_full_bufs();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    // Dynamic address 0x77 for the first Virtual Target, static address 0x75 for the second.
    wr(targ, "TARG_ADDR_0", 32'h8077_0000);
    wr(targ, "TARG_ADDR_1", 32'h0000_8075);
    wr(targ, "TARG_ENABLE", 32'h3);
    // DAT entry 3 for 0x77, with retries after a NACK; entry 5 for 0x75.
    wr_dat(3, 32'h60f7_0000);
    wr_dat(5, 32'h0075_0000);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
    get_rand_words(data, 48);
    wr_port(targ, "TX0_DATA_PORT", data);
    // A two-phase Private Read from DAT entry 3, then a Private Write to entry 5.
    wr_cmd(32'h2003_0028, 32'h0060_0000);
    wr_cmd(32'he003_0028, 32'h0060_0000);
    wr_cmd(32'hc005_0018, 32'h00c0_0000);
    // The Target NACKs the read until it has a Tx descriptor.
    wait_ns(3_000);
    wr(targ, "TX0_DATA_DESC", 32'hc0);
    wait_ns(850_000);
    wait_for(ctrl, "QUEUE_STATUS_LEVEL", 32'hff00, 32'h0200, 100_000);
    repeat (2) begin
      bit [31:0] rsp;
      rd(ctrl, "RESPONSE_QUEUE_PORT", rsp);
    end
    // The data for the write.
    get_rand_words(data, 48);
    wr_port(ctrl, "XFER_DATA_PORT", data);
    wait_ns(75_000);
    wait_for(ctrl, "QUEUE_STATUS_LEVEL", 32'hff00, 32'h0100, 100_000);
    begin
      bit [31:0] rsp;
      rd(ctrl, "RESPONSE_QUEUE_PORT", rsp);
    end
  endtask

  protected task prn_autocmd();
    bit [31:0] data[$];
    enable_targ_full_bufs();
    shorten_poll_interval();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    // DAT entry 4 for the Target at 0x1b, which accepts IBIs with payload, and an Auto-Command
    // with SDR3 that always fetches.
    wr_dat(4, 32'h009b_1000, 32'h0003_0000);
    // Create some bus activity.
    wr(ctrl, "PHY_CONFIG", 32'h8970_0003);
    wr(ctrl, "PHY_CONFIG", 32'h0);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    // Private Read data, a Pending Read Notification, then the Tx descriptor for the data.
    get_rand_words(data, 127);
    wr_port(targ, "TX0_DATA_PORT", data);
    wr(targ, "TX0_DATA_DESC", 32'hea00_0000);
    wr(targ, "TX0_DATA_DESC", 32'h1fc);
    // Enable the polling of the bus, into which the Target arbitrates.
    wr(ctrl, "BUS_CONTROL", 32'h8000_0000);
    wait_ns(10_000_000);
  endtask

  virtual task body();
    case (test)
      "slow":        slow();
      "targ_reset":  targ_reset();
      "ctrl_abt":    ctrl_abt();
      "prn_autocmd": prn_autocmd();
      default:       `uvm_fatal(`gfn, $sformatf("Unknown test %0s", test))
    endcase
  endtask : body

endclass : i3c_peer_misc_vseq
