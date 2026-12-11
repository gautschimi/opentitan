// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// SDR Direct Write to a Group Address.
//
// Ported from cfg_grp_addr of the pre-DV test bench.
// - Subscribe the Target to group address 0x65 with a Direct SETGRPA.
// - Send a Private Write of 16 bytes to the group address, and check that the Target receives it.
class i3c_group_addr_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_group_addr_vseq)

  `uvm_object_new

  virtual task body();
    bit [31:0] data[$];
    bit [31:0] exp[$];

    wr(ctrl, "PIO_CONTROL", 32'h3);
    wr(targ, "TARG_ADDR_0", 32'h801b_0000);
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    enable_targ();
    // DAT entry 0 for the Target at 0x1b, entry 1 for the group address 0x65.
    wr_dat(0, 32'h001b_0000);
    wr_dat(1, 32'h0065_0000);
    get_rand_words(data, 48);
    wr_port(ctrl, "XFER_DATA_PORT", data);
    // Direct SETGRPA (0x9b) to the Target, assigning group address 0x65.
    wr_cmd(32'h0000_cd81, 32'h0000_0000);
    wr_cmd(32'hc080_cd81, 32'h0000_00ca);
    // Private Write of 16 bytes to DAT entry 1.
    wr_cmd(32'hc001_0028, 32'h0010_0000);
    wait_for(targ, "TARG_BUF_STATUS_LEVEL", 32'hfff, 32'h4, 400_000);
    get_rx_words(exp, data, 'h10);
    chk_port(targ, "RX_DATA_PORT", exp);
    // The Rx descriptor reports the group address.
    chk(targ, "RX_DATA_DESC", 32'hc0e5_8010);
  endtask : body

endclass : i3c_group_addr_vseq
