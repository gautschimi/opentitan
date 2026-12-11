// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Transfers to addresses that no device answers.
//
// Ported from cfg_nein and, with `scan` set, cfg_scan of the pre-DV test bench.
// - nein: a Private Write to an absent device, with three retries; the Controller reports NACK.
// - scan: a Private Write of one byte to every address, through all 32 DAT entries; the Controller
//   reports NACK, or NOT_SUPPORTED for the addresses that the I3C specification reserves.
class i3c_nack_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_nack_vseq)

  // Scan all addresses rather than retrying one.
  bit scan = 1'b0;

  function new(string name = "");
    super.new(name);
    void'($value$plusargs("scan=%0b", scan));
  endfunction

  // Return whether the I3C specification reserves `addr`, so that the Controller does not send it.
  protected function bit is_reserved_addr(bit [6:0] addr);
    return addr inside {7'h00, 7'h02, 7'h3e, 7'h5e, 7'h6e, 7'h76, 7'h7a, 7'h7c, 7'h7f};
  endfunction

  protected task nein();
    bit [31:0] data[$];
    // Up to 3 retries for this device.
    wr_dat(0, 32'h6013_0000);
    get_rand_words(data, 127);
    wr_port(ctrl, "XFER_DATA_PORT", data);
    // Private Write of 192 bytes with TID 4.
    wr_cmd(32'hc000_0020, 32'h00c0_0000);
    wait_for(ctrl, "QUEUE_STATUS_LEVEL", '1, 32'h110, 4_000_000);
    // NACK, TID 4, and the data length unchanged.
    chk(ctrl, "RESPONSE_QUEUE_PORT", 32'h5400_00c0);
  endtask

  protected task scan_addrs();
    bit [31:0] data[$];
    get_rand_words(data, 127);
    wr_port(ctrl, "XFER_DATA_PORT", data);
    for (int unsigned block = 0; block < 128 / 32; block++) begin
      // No retries; every DAT entry, so that the DAT cache is updated for each entry.
      for (int unsigned idx = 0; idx < 32; idx++) wr_dat(idx, (32 * block + idx) << 16);
      for (int unsigned idx = 0; idx < 32; idx++) begin
        bit [6:0]  addr = 7'(32 * block + idx);
        bit [3:0]  exp_err = is_reserved_addr(addr) ? 4'ha : 4'h5;
        // Private Write of one byte with TID 4.
        wr_cmd(32'hc000_0020 | (idx << 16), 32'h0001_0000);
        wait_for(ctrl, "QUEUE_STATUS_LEVEL", '1, 32'h110, 140_000);
        chk(ctrl, "RESPONSE_QUEUE_PORT", {exp_err, 28'h400_0001});
      end
    end
  endtask

  virtual task body();
    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    // No Target addresses; with `scan`, no Virtual Target either, so that none answers the I3C
    // Broadcast Address.
    wr(targ, "TARG_ENABLE", scan ? 32'h0 : 32'hf);
    wr(targ, "TARG_CONTROL", 32'h1);
    wait_for(targ, "TARG_STATUS", 32'h4000_0000, 32'h4000_0000, 60_000);
    if (scan) begin
      scan_addrs();
    end else begin
      nein();
    end
  endtask : body

endclass : i3c_nack_vseq
