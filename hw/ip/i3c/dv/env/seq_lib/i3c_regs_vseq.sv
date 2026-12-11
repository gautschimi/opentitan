// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Register-level functions that the common CSR and memory tests do not cover.
//
// Ported from cfg_dir_drive, cfg_soft_rsts, cfg_dxt, cfg_extcaps, cfg_buffers and cfg_swbuf of the
// pre-DV test bench; `test` selects:
// - dir_drive: the Controller drives SCL and SDA directly (PHY_CONFIG), first open-drain and then
//   push-pull, and the Target observes them (TARG_STATE_DEBUG).
// - soft_rsts: the software resets of the HCI and of the TTI return their registers to reset.
// - dxt: the section offsets of the DAT and the DCT, and the bits that their entries store.
// - extcaps: the linked list of Extended Capability headers.
// - buffers: reads from empty queue ports return NoData; writes to the ports are accepted.
// - swbuf: software access to both halves of the message buffer, with BUFFER_CONTROL switched
//   between the accesses, and byte writes.
class i3c_regs_vseq extends i3c_directed_base_vseq;
  `uvm_object_utils(i3c_regs_vseq)

  string test = "dir_drive";

  function new(string name = "");
    super.new(name);
    void'($value$plusargs("regs_test=%0s", test));
  endfunction

  virtual task pre_start();
    // The scoreboard models the BUFFER window as one page, so it cannot check reads after a page
    // switch; this test checks the data itself.
    if (test == "swbuf") cfg.en_scb_mem_chk = 1'b0;
    super.pre_start();
  endtask

  protected task dir_drive();
    wr(ctrl, "HC_CONTROL", 32'h8000_0000);
    // Direct driving, with the high-keepers enabled.
    wr(ctrl, "PHY_CONFIG", 32'h8970_0003);
    cfg.clk_rst_vif.wait_clks(16);
    // Toggle SCL and SDA in anti-phase, first open-drain and then push-pull.
    repeat (8) begin
      wr(ctrl, "PHY_CONFIG", 32'h8870_0003);
      wr(ctrl, "PHY_CONFIG", 32'h8960_0003);
    end
    cfg.clk_rst_vif.wait_clks(8);
    wr(ctrl, "PHY_CONFIG", 32'h8990_0003);
    cfg.clk_rst_vif.wait_clks(8);
    repeat (8) begin
      wr(ctrl, "PHY_CONFIG", 32'h8890_0003);
      wr(ctrl, "PHY_CONFIG", 32'h8980_0003);
    end
    cfg.clk_rst_vif.wait_clks(8);
    // Send a pattern through SCL (PHY_CONFIG bit 24) and SDA (bit 20) and check that the Target
    // observes it, first with SDA open-drain and then push-pull.
    for (int unsigned d = 0; d < 2; d++) begin
      bit [31:0] init = d ? 32'h8880_0003 : 32'h8860_0003;
      bit [31:0] patt = 32'hfedc_ba98;
      wr(ctrl, "PHY_CONFIG", init);
      while (patt != 0) begin
        wr(ctrl, "PHY_CONFIG", init | ((patt & 1) << 24) | ((patt & 2) << 19));
        cfg.clk_rst_vif.wait_clks(8);
        chk(targ, "TARG_STATE_DEBUG", patt & 3);
        patt >>= 2;
      end
    end
  endtask

  protected task soft_rsts();
    wr(ctrl, "QUEUE_THLD_CTRL", 32'hffff_ffff);
    wr(targ, "TARG_QUEUE_THLD_CTRL", 32'h7fff_ffff);
    // Software reset of the HCI.
    wr(ctrl, "RESET_CONTROL", 32'h1);
    cfg.clk_rst_vif.wait_clks(8);
    chk(ctrl, "QUEUE_THLD_CTRL", 32'h0101_0101);
    // Software reset of the TTI.
    wr(targ, "TARG_CONTROL", 32'h8000_0000);
    cfg.clk_rst_vif.wait_clks(8);
    chk(targ, "TARG_QUEUE_THLD_CTRL", 32'h0100_0100);
  endtask

  protected task dxt();
    // The section offsets are relative to HCI_VERSION, with the entry size in bits 19:12.
    uvm_reg_addr_t base = get_addr("HCI_VERSION");
    chk(ctrl, "DAT_SECTION_OFFSET", 32'h2_0000 | 32'(get_addr("DAT") - base));
    chk(ctrl, "DCT_SECTION_OFFSET", 32'h2_0000 | 32'(get_addr("DCT") - base));
    // The bits that a DCT and a DAT entry store.
    for (int unsigned w = 0; w < 4; w++) wr(ctrl, "DCT", '1, 4 * w);
    for (int unsigned w = 0; w < 2; w++) wr(ctrl, "DAT", '1, 4 * w);
    chk(ctrl, "DCT", 32'hffff_ffff, 'h0);
    chk(ctrl, "DCT", 32'h0000_ffff, 'h4);
    chk(ctrl, "DCT", 32'h0000_ffff, 'h8);
    chk(ctrl, "DCT", 32'h0000_00ff, 'hc);
    chk(ctrl, "DAT", 32'hfcff_f07f, 'h0);
    chk(ctrl, "DAT", 32'h07ff_ffff, 'h4);
  endtask

  protected task extcaps();
    uvm_reg_addr_t base = get_addr("HCI_VERSION");
    bit [31:0]     offset;
    bit [31:0]     cap;
    int unsigned   num_caps = 0;
    // Walk the list: each header gives the length of its capability in words, in bits 23:8.
    rd(ctrl, "EXT_CAPS_SECTION_OFFSET", offset);
    do begin
      access(ctrl, "HCI_VERSION", 1'b0, cap, offset);
      `uvm_info(`gfn, $sformatf("Extended Capability header 0x%08h at offset 0x%0h", cap,
                                offset), UVM_MEDIUM)
      offset += 4 * (cap >> 8);
      num_caps++;
      `DV_CHECK_LE_FATAL(num_caps, 16, "The list of Extended Capabilities does not end")
    end while (cap != 32'h100);
    chk(ctrl, "ID_EXTCAP_HEADER", 32'h0000_0401);
    chk(ctrl, "CTRL_CFG_EXTCAP_HEADER", 32'h0000_0202);
    chk(ctrl, "DBR_EXTCAP_HEADER", 32'h0000_020b);
    chk(ctrl, "DEBUG_EXTCAP_HEADER", 32'h0000_060c);
    chk(ctrl, "STBY_CR_EXTCAP_HEADER", 32'h0000_0e12);
    chk(ctrl, "TTI_EXTCAP_HEADER", 32'h0000_59c8);
    chk(ctrl, "TARGEXT_EXTCAP_HEADER", 32'h0000_01c0);
  endtask

  protected task buffers();
    string hci_ports[] = '{"COMMAND_QUEUE_PORT", "RESPONSE_QUEUE_PORT", "XFER_DATA_PORT",
                           "IBI_PORT"};
    string tti_ports[] = '{"TX0_DATA_PORT", "TX1_DATA_PORT", "RX_DATA_PORT", "IBI_DATA_PORT",
                           "TX0_DATA_DESC", "TX1_DATA_DESC", "RX_DATA_DESC", "IBI_DESC",
                           "ASYNC_QUEUE"};
    foreach (hci_ports[i]) chk(ctrl, hci_ports[i], NoData);
    wr(ctrl, "COMMAND_QUEUE_PORT", 32'h0c03_3a7d);
    wr(ctrl, "RESPONSE_QUEUE_PORT", 32'h5e57_075e);
    wr(ctrl, "XFER_DATA_PORT", 32'hda7a_da7a);
    wr(ctrl, "IBI_PORT", 32'h01b1_7057);
    foreach (tti_ports[i]) chk(targ, tti_ports[i], NoData);
    wr(targ, "TX0_DATA_PORT", 32'h7000_da7a);
    wr(targ, "TX1_DATA_PORT", 32'h7100_da7a);
    wr(targ, "RX_DATA_PORT", 32'h5ead_da7a);
    wr(targ, "IBI_DATA_PORT", 32'h1b10_da7a);
    wr(targ, "TX0_DATA_DESC", 32'h7000_de5c);
    wr(targ, "TX1_DATA_DESC", 32'h7100_de5c);
    wr(targ, "RX_DATA_DESC", 32'h5ead_de5c);
    wr(targ, "IBI_DESC", 32'h1b10_de5c);
    wr(targ, "ASYNC_QUEUE", 32'ha51c_a51c);
  endtask

  protected task swbuf();
    // The BUFFER window maps the whole 4 KiB message buffer.
    // As in the pre-DV script, the test uses its two 2 KiB halves.
    // SW_ADDR_HI only selects a page when the buffer is larger than the window.
    // So both halves must keep their data whatever its value.
    localparam int unsigned PageWords = 'h800 / 4;
    localparam int unsigned Half1Offset = 'h800;
    bit [31:0] page0[$], page1[$];
    get_rand_words(page0, PageWords);
    get_rand_words(page1, PageWords);
    foreach (page0[i]) wr(ctrl, "BUFFER", page0[i], 4 * i);
    foreach (page0[i]) chk(ctrl, "BUFFER", page0[i], 4 * i);
    // Second half.
    wr(ctrl, "BUFFER_CONTROL", 32'h1000_0000);
    foreach (page1[i]) wr(ctrl, "BUFFER", page1[i], Half1Offset + 4 * i);
    wr(ctrl, "BUFFER_CONTROL", 32'h0);
    foreach (page0[i]) chk(ctrl, "BUFFER", page0[i], 4 * i);
    wr(ctrl, "BUFFER_CONTROL", 32'h1000_0000);
    foreach (page1[i]) chk(ctrl, "BUFFER", page1[i], Half1Offset + 4 * i);
    wr(ctrl, "BUFFER_CONTROL", 32'h0);
    // Byte writes.
    wr(ctrl, "BUFFER", 32'h1234_5678);
    chk(ctrl, "BUFFER", 32'h1234_5678);
    wr(ctrl, "BUFFER", 32'hffff_ff87, 0, 4'b0001);
    chk(ctrl, "BUFFER", 32'h1234_5687);
    wr(ctrl, "BUFFER", 32'hffff_a9ff, 0, 4'b0010);
    chk(ctrl, "BUFFER", 32'h1234_a987);
    wr(ctrl, "BUFFER", 32'hffcb_ffff, 0, 4'b0100);
    chk(ctrl, "BUFFER", 32'h12cb_a987);
    wr(ctrl, "BUFFER", 32'hedff_ffff, 0, 4'b1000);
    chk(ctrl, "BUFFER", 32'hedcb_a987);
  endtask

  virtual task body();
    case (test)
      "dir_drive": dir_drive();
      "soft_rsts": soft_rsts();
      "dxt":       dxt();
      "extcaps":   extcaps();
      "buffers":   buffers();
      "swbuf":     swbuf();
      default:     `uvm_fatal(`gfn, $sformatf("Unknown test %0s", test))
    endcase
  endtask : body

endclass : i3c_regs_vseq
