// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Direct GET CCCs from the Controller of the peer to the Target of the DUT.
//
// Ported from cfg_getbcr and cfg_getdaa_info of the pre-DV test bench; `daa_info` selects:
// - GETBCR from both Virtual Targets: the first one returns the BCR that software set, the second
//   one its reset value.
// - GETBCR, GETDCR and GETPID from the first Virtual Target, which DAA needs. The pre-DV test only
//   reported the values; this checks them.
class i3c_get_ccc_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_get_ccc_vseq)

  bit daa_info = 1'b0;

  function new(string name = "");
    super.new(name);
    needs_peer = 1'b1;
    void'($value$plusargs("daa_info=%0b", daa_info));
  endfunction

  virtual task body();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    enable_targ_full_bufs();
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    wr(targ, "TARG_ADDR_0", 32'h806a_0000);
    if (!daa_info) wr(targ, "TARG_ADDR_1", 32'h802b_0000);
    // BCR 0xbc, DCR 0xdc and PID 0x0fe9_8765_4321 for the first Virtual Target.
    wr(targ, "TARG_CHAR_0", 32'hbcdc_0fe9);
    wr(targ, "TARG_PID_LO_0", 32'h8765_4321);
    // DAT entry 0 for address 0x6a, the last entry for 0x2b.
    wr_dat(0, 32'h00ea_0000);
    if (!daa_info) wr_dat(31, 32'h00ab_0000);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, 60_000);

    if (daa_info) begin
      // GETBCR (0x8e), GETDCR (0x8f) and GETPID (0x8d) from DAT entry 0.
      wr_cmd(32'he000_c700, 32'h0001_0000);
      wr_cmd(32'he000_c780, 32'h0001_0000);
      wr_cmd(32'he000_c680, 32'h0006_0000);
      wait_for(ctrl, "QUEUE_STATUS_LEVEL", 32'hff00, 32'h0300, 200_000);
      chk(ctrl, "XFER_DATA_PORT", 32'hbc);
      chk(ctrl, "XFER_DATA_PORT", 32'hdc);
      // The PID, most significant byte first.
      chk(ctrl, "XFER_DATA_PORT", 32'h6587_e90f);
      chk(ctrl, "XFER_DATA_PORT", 32'h0000_2143);
    end else begin
      // GETBCR from DAT entry 0, and from the last entry.
      wr_cmd(32'he000_c700, 32'h0001_0000);
      wr_cmd(32'he01f_c700, 32'h0001_0000);
      wait_for(ctrl, "QUEUE_STATUS_LEVEL", 32'hff00, 32'h0200, 100_000);
      // One word of data for each response.
      chk(ctrl, "DATA_BUFFER_STATUS_LEVEL", 32'h0280);
      chk(ctrl, "XFER_DATA_PORT", 32'hbc);
      // The reset value of the BCR.
      chk(ctrl, "XFER_DATA_PORT", 32'h3e);
    end
  endtask : body

endclass : i3c_get_ccc_vseq
