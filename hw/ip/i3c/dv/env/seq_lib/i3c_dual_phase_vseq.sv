// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Two-phase transfers, which end their first phase with an HDR Restart or an SDR Repeated START.
//
// Ported from cfg_priv_dual_phase of the pre-DV test bench.
// - A two-phase HDR-DDR Write, with HDR Restart and then HDR Exit.
// - A two-phase SDR Write, with Repeated START and then STOP.
// Each phase carries 16 bytes, so the Target receives 64 bytes.
class i3c_dual_phase_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_dual_phase_vseq)

  `uvm_object_new

  virtual task body();
    bit [31:0] data[$];
    bit [31:0] exp[$];

    enable_targ_full_bufs();
    wr(targ, "TARG_ADDR_0", 32'h8037_0000);
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);
    wr_dat(0, 32'h0037_0000);
    get_rand_words(data, 48);
    wr_port(ctrl, "XFER_DATA_PORT", data);
    // HDR-DDR Write; HDR Restart and then HDR Exit.
    wr_cmd(32'h5800_0028, 32'h0010_0000);
    wr_cmd(32'hd800_0028, 32'h0010_0000);
    // SDR Write; Repeated START and then STOP.
    wr_cmd(32'h4000_0028, 32'h0010_0000);
    wr_cmd(32'hc000_0028, 32'h0010_0000);
    // Wait for all 16 words at the Target.
    wait_for(targ, "TARG_BUF_STATUS_LEVEL", 32'hfff, 32'h10, 200_000);
    // The pre-DV test did not check the data; it is the 64 bytes that the Controller sent.
    get_rx_words(exp, data, 'h40);
    chk_port(targ, "RX_DATA_PORT", exp);
  endtask : body

endclass : i3c_dual_phase_vseq
