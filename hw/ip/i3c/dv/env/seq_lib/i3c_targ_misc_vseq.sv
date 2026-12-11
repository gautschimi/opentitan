// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Enabling, disabling and other Target functions, with the Controller and the Target of the DUT.
//
// Ported from cfg_disable, cfg_ext_info, cfg_data_sink, cfg_async_evt and cfg_hj_passive of the
// pre-DV test bench; `test` selects:
// - disable: enable both sides, check that the Target connects, then software resets and disables.
// - ext_info: TARG_EXT_STATUS, which reflects the Target extension hardware if the block has it.
// - data_sink: TARG_SINK_CONTROL discards the data of a Tx data queue.
// - async_evt: the Target reports bus events. The pre-DV test only enabled the reporting.
// - hj_passive: the Controller polls the idle bus for passive Hot-Join Targets. The pre-DV test only
//   checked that this runs.
class i3c_targ_misc_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_targ_misc_vseq)

  string test = "disable";

  localparam bit [31:0] TargsM1 = (NumTargets - 1) << 27;

  function new(string name = "");
    super.new(name);
    void'($value$plusargs("targ_misc=%0s", test));
  endfunction

  protected task disable_test();
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
    wait_ns(2_000);
    // Present, out of reset and connected after the Bus Available time.
    chk(targ, "TARG_STATUS", 32'he000_0000 | TargsM1);
    // Software reset of the Target side, then disable it.
    wr(targ, "TARG_CONTROL", 32'h8000_0001);
    wait_ns(10_000);
    wr(targ, "TARG_CONTROL", 32'h0);
    wait_ns(1_000);
    // Disable the Controller, then reset it.
    wr(ctrl, "HC_CONTROL", 32'h0);
    wait_ns(2_000);
    wr(ctrl, "RESET_CONTROL", 32'h1);
    wait_ns(5_000);
  endtask

  protected task ext_info();
    // TARG_EXT_STATUS.PRESENT reports the extension, and its INFO field holds what software
    // writes; without the extension, the register reads as zero.
    bit [31:0] present = TargetExt ? 32'h8000_0000 : 32'h0;
    bit [31:0] info_mask = TargetExt ? 32'hffff : 32'h0;
    bit [31:0] infos[3] = '{32'hffff, 32'h0, 32'h9ec7};
    chk(targ, "TARG_STATUS", 32'h8000_0000 | TargsM1);
    chk(targ, "TARG_EXT_STATUS", present);
    foreach (infos[i]) begin
      wr(targ, "TARG_EXT_STATUS", infos[i]);
      chk(targ, "TARG_EXT_STATUS", present | (infos[i] & info_mask));
    end
    wr(targ, "TARG_ENABLE", 32'hf);
    wr(targ, "TARG_CONTROL", 32'h1);
    wait_ns(7_000);
    chk(targ, "TARG_STATUS", 32'he000_0000 | TargsM1);
    chk(targ, "TARG_EXT_STATUS", present | (32'h9ec7 & info_mask));
  endtask

  protected task data_sink();
    bit [31:0] level;
    bit [31:0] data[$];
    enable_targ_full_bufs();
    rd(targ, "TARG_TX_QUEUE_STATUS_LEVEL_0", level);
    // 127 words for Virtual Target 0, which the sink then removes.
    get_rand_words(data, 127);
    wr_port(targ, "TX0_DATA_PORT", data);
    // BUFFER 2 is the Tx Data buffer of Virtual Target 0.
    // The pre-DV script wrote 1, which selects the IBI Descriptor queue.
    wr(targ, "TARG_SINK_CONTROL", 32'h807e_2000);
    // The queue returns to its previous level after about one word per clock cycle.
    wait_for(targ, "TARG_TX_QUEUE_STATUS_LEVEL_0", '1, level, 10_000);
  endtask

  protected task async_evt();
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", 32'h3);
    chk(targ, "TARG_CONTROL", 32'h1);
    // Report bus events in the asynchronous event queue.
    wr(targ, "TARG_ASYNC_EVT_CONTROL", 32'h20);
    wait_ns(260_000);
  endtask

  protected task hj_passive();
    shorten_poll_interval();
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    // Create some bus activity.
    wr(ctrl, "PHY_CONFIG", 32'h8970_0003);
    wr(ctrl, "PHY_CONFIG", 32'h0);
    // Enable the polling.
    wr(ctrl, "BUS_CONTROL", 32'h8000_0000);
    wait_ns(1_000_000);
  endtask

  virtual task body();
    case (test)
      "disable":    disable_test();
      "ext_info":   ext_info();
      "data_sink":  data_sink();
      "async_evt":  async_evt();
      "hj_passive": hj_passive();
      default:      `uvm_fatal(`gfn, $sformatf("Unknown test %0s", test))
    endcase
  endtask : body

endclass : i3c_targ_misc_vseq
