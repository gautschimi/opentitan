// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Address blocking by the Controller (BLOCKED_ADDR).
//
// Ported from cfg_blocking of the pre-DV test bench.
// - Block the address of the Target with the first and then with the second blocking entry, and
//   check that the Controller rejects a Private Write to it with NOT_SUPPORTED.
// - Unblock the address and check that the Private Write completes.
class i3c_addr_blocking_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_addr_blocking_vseq)

  `uvm_object_new

  // Issue a Private Write of 16 bytes with TID 5 to DAT entry 0 and check the response.
  protected task write_and_check(bit [31:0] exp_rsp, int unsigned timeout_ns);
    wr_cmd(32'hc000_0028, 32'h0010_0000);
    wait_for(ctrl, "QUEUE_STATUS_LEVEL", 32'hff0, 32'h110, timeout_ns);
    chk(ctrl, "RESPONSE_QUEUE_PORT", exp_rsp);
  endtask

  virtual task body();
    bit [31:0] data[$];

    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_0", 32'h801b_0000);
    enable_targ();
    wr_dat(0, 32'h001b_0000);
    get_rand_words(data, 48);
    wr_port(ctrl, "XFER_DATA_PORT", data);

    // Block address 0x1b with the first entry. The Controller rejects the command as soon as it
    // has read the address from the DAT: NOT_SUPPORTED, TID 5, and the data length unchanged.
    wr(ctrl, "BLOCKED_ADDR", 32'h7f00_7f1b);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    write_and_check(32'ha500_0010, 2_000);
    // Block it with the second entry, through a mask.
    wr(ctrl, "BLOCKED_ADDR", 32'h5010_7f00);
    write_and_check(32'ha500_0010, 2_000);
    // Unblock it; the transfer completes: success, TID 5.
    wr(ctrl, "BLOCKED_ADDR", 32'h7f00_7f00);
    write_and_check(32'h0500_0000, 50_000);
  endtask : body

endclass : i3c_addr_blocking_vseq
