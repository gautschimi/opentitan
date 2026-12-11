// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

// Base sequence of the directed tests that were ported from the pre-DV test bench
// (hw/ip/i3c/pre_dv/tb).
//
// Each test programs the Controller and the Target through their registers, starts transfers on the
// I3C bus and checks the results through the registers of both sides.
// There is no I3C bus agent yet, so the Controller and the Target check each other:
// - Tests that need one device use the Controller and the Target of the DUT on its own bus.
// - Tests that need two devices (`needs_peer`) use the peer as the Controller and the DUT as the
//   Target, as in Earl Grey, where one instance of the block can be the Controller of a bus and
//   the other a Target on it. They need the `I3C_PEER` build mode.
//
// The helpers address registers, queue ports and windows by the names of i3c.hjson, so that the
// tests read like the register-level programming that software does.
class i3c_directed_base_vseq extends i3c_base_vseq;
  `uvm_object_utils(i3c_directed_base_vseq)

  // The instance of the I3C block that an access goes to.
  typedef enum bit {
    Dut  = 1'b0,
    Peer = 1'b1
  } i3c_dev_e;

  // Value that a read from an empty queue port returns.
  localparam bit [31:0] NoData = 32'hdecea5ed;

  // Does the test need the peer as the Controller?
  bit needs_peer = 1'b0;

  // The instances that act as the Controller and as the Target.
  i3c_dev_e ctrl = Dut;
  i3c_dev_e targ = Dut;

  `uvm_object_new

  virtual task pre_start();
    if (needs_peer) begin
      `DV_CHECK_FATAL(cfg.has_peer, "This test needs the I3C_PEER build mode")
      ctrl = Peer;
    end
    super.pre_start();
  endtask

  // Return the address of a register, a queue port or a window, by its name in i3c.hjson.
  //
  // The queue ports are words in the HCI_PORTS and TTI_PORTS windows.
  // DAT, DCT and BUFFER name the first word of their window.
  protected function uvm_reg_addr_t get_addr(string name);
    string  n = name.tolower();
    uvm_reg rg;
    case (n)
      // HCI queue ports.
      "command_queue_port":  return ral.hci_ports.get_address(0);
      "response_queue_port": return ral.hci_ports.get_address(1);
      "xfer_data_port":      return ral.hci_ports.get_address(2);
      "ibi_port":            return ral.hci_ports.get_address(3);
      // TTI queue ports.
      "rx_data_desc":        return ral.tti_ports.get_address(0);
      "rx_data_port":        return ral.tti_ports.get_address(1);
      "ibi_desc":            return ral.tti_ports.get_address(2);
      "ibi_data_port":       return ral.tti_ports.get_address(3);
      "async_queue":         return ral.tti_ports.get_address(4);
      "tx0_data_desc":       return ral.tti_ports.get_address(5);
      "tx1_data_desc":       return ral.tti_ports.get_address(6);
      "tx0_data_port":       return ral.tti_ports.get_address(9);
      "tx1_data_port":       return ral.tti_ports.get_address(10);
      // Windows.
      "dat":                 return ral.dat.get_address(0);
      "dct":                 return ral.dct.get_address(0);
      "buffer":              return ral.buffer.get_address(0);
      default: begin
        rg = ral.get_reg_by_name(n);
        `DV_CHECK_FATAL(rg != null, $sformatf("No register or port named %0s", name))
        return rg.get_address();
      end
    endcase
  endfunction

  // Access a word of `dev` at `byte_offset` from the register, queue port or window `name`.
  protected task access(i3c_dev_e dev, string name, bit write, inout bit [31:0] data,
                        input int unsigned byte_offset = 0, bit [3:0] mask = '1);
    tl_sequencer sqr = (dev == Peer) ? p_sequencer.peer_tl_sequencer_h : p_sequencer.tl_sequencer_h;
    tl_access(.addr(get_addr(name) + byte_offset), .write(write), .data(data), .mask(mask),
              .tl_sequencer_h(sqr));
  endtask

  // Write a word.
  protected task wr(i3c_dev_e dev, string name, bit [31:0] data, int unsigned byte_offset = 0,
                    bit [3:0] mask = '1);
    access(dev, name, 1'b1, data, byte_offset, mask);
  endtask

  // Read a word.
  protected task rd(i3c_dev_e dev, string name, output bit [31:0] data,
                    input int unsigned byte_offset = 0);
    access(dev, name, 1'b0, data, byte_offset);
  endtask

  // Read a word and check the bits in `mask` against `exp`.
  protected task chk(i3c_dev_e dev, string name, bit [31:0] exp, int unsigned byte_offset = 0,
                     bit [31:0] mask = '1);
    bit [31:0] data;
    rd(dev, name, data, byte_offset);
    `DV_CHECK_EQ(data & mask, exp & mask,
                 $sformatf("%0s %0s+0x%0h", dev.name(), name.toupper(), byte_offset))
  endtask

  // Poll a register until the bits in `mask` equal `val`, for at most `timeout_ns`.
  protected task wait_for(i3c_dev_e dev, string name, bit [31:0] mask, bit [31:0] val,
                          int unsigned timeout_ns);
    bit [31:0] data;
    `DV_SPINWAIT(
      do begin
        rd(dev, name, data);
      end while ((data & mask) != val);,
      $sformatf("%0s %0s & 0x%0h did not become 0x%0h, last read 0x%0h", dev.name(),
                name.toupper(), mask, val, data),
      timeout_ns)
  endtask

  // Wait for `ns` nanoseconds of IP clock cycles.
  protected task wait_ns(int unsigned ns);
    cfg.clk_rst_vif.wait_clks((ns * ClkFreqMhz + 999) / 1000);
  endtask

  // Write words to a queue port.
  protected task wr_port(i3c_dev_e dev, string name, bit [31:0] words[$]);
    foreach (words[i]) wr(dev, name, words[i]);
  endtask

  // Read words from a queue port and check them.
  protected task chk_port(i3c_dev_e dev, string name, bit [31:0] exp[$]);
    foreach (exp[i]) chk(dev, name, exp[i]);
  endtask

  // Return `num` random words.
  protected function void get_rand_words(output bit [31:0] words[$], input int unsigned num);
    words.delete();
    repeat (num) words.push_back($urandom);
  endfunction

  // Return the words that hold the `len` bytes at the start of `src`, with the bytes beyond `len`
  // cleared, as the receiver of a transfer of `len` bytes presents them.
  // If `empty_after` is set, append the value that a read from the then empty queue returns.
  protected function void get_rx_words(output bit [31:0] words[$], input bit [31:0] src[$],
                                       int unsigned len, bit empty_after = 1'b1);
    words.delete();
    for (int unsigned w = 0; w < (len + 3) / 4; w++) begin
      bit [31:0] word = src[w];
      for (int unsigned b = 0; b < 4; b++) begin
        if (4 * w + b >= len) word[8*b +: 8] = '0;
      end
      words.push_back(word);
    end
    if (empty_after) words.push_back(NoData);
  endfunction

  // Write a Device Address Table entry of the Controller.
  protected task wr_dat(int unsigned idx, bit [31:0] word0, bit [31:0] word1 = '0);
    wr(ctrl, "DAT", word0, 8 * idx);
    wr(ctrl, "DAT", word1, 8 * idx + 4);
  endtask

  // Write a Command Descriptor to the Controller.
  protected task wr_cmd(bit [31:0] word0, bit [31:0] word1);
    wr(ctrl, "COMMAND_QUEUE_PORT", word0);
    wr(ctrl, "COMMAND_QUEUE_PORT", word1);
  endtask

  // Enable the Target and wait until it monitors the bus (TARG_STATUS.CONNECTED).
  protected task enable_targ(bit [31:0] targ_enable = 32'h3, int unsigned timeout_ns = 60_000);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_ENABLE", targ_enable);
    chk(targ, "TARG_CONTROL", 32'h1);
    wait_for(targ, "TARG_STATUS", 32'h2000_0000, 32'h2000_0000, timeout_ns);
  endtask

  // Enable the Target and give it all the space of the Tx buffers and Tx descriptor queues, as the
  // `en_target` script of the pre-DV test bench does.
  protected task enable_targ_full_bufs();
    wr(targ, "TARG_ADDR_0", 32'h801b_0000);
    wr(targ, "TARG_CONTROL", 32'h1);
    wr(targ, "TARG_TXBUF_CONFIG_0", 32'h024f_01d0);
    wr(targ, "TARG_TXBUF_CONFIG_1", 32'h02cf_0250);
    wr(targ, "TARG_TXDESC_CONFIG_0", 32'h03bf_03b0);
    wr(targ, "TARG_TXDESC_CONFIG_1", 32'h03cf_03c0);
    wr(targ, "TARG_ENABLE", 32'h3);
    chk(targ, "TARG_CONTROL", 32'h1);
  endtask

  // Shorten the interval of the bus polling timer of the Controller.
  protected task shorten_poll_interval();
    bit [31:0] tm;
    rd(ctrl, "INTERVAL_TIME2", tm);
    wr(ctrl, "INTERVAL_TIME2", (tm & 32'hffff_00ff) | 32'h8800);
  endtask

endclass : i3c_directed_base_vseq
