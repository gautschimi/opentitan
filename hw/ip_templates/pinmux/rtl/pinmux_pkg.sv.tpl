// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

<%!
  from ipgen.pinmux_gen import (INSEL_NUM_CONST, OUTSEL_NUM_CONST, check_params,
                                dio_pad_source_in_primary, gen_index_label, mio_insel_idx_layout,
                                mio_insel_legal, mio_insel_resvals, mio_outsel_idx_layout,
                                mio_outsel_in_primary, mio_outsel_legal, mio_outsel_resvals,
                                mio_pad_muxed_in_primary, mio_periph_in_partition, pad_attr_sv,
                                sv_hex)
%>\
package pinmux_pkg;

  import pinmux_reg_pkg::*;
  import prim_pad_wrapper_pkg::*;

  parameter int NumIOs     = NMioPads + NDioPads;
  parameter int NDFTStraps = 2;
  parameter int NTapStraps = 2;

  // Since the target-specific top-levels often have slightly different debug signal positions, we
  // need a way to pass this info from the target specific top-level into the pinmux logic. The
  // datastructure below serves this purpose. Note that all the indices below are with respect to
  // the concatenated {DIO, MIO} packed array.
  typedef struct packed {
  % if enable_strap_sampling:
    integer                   tck_idx;
    integer                   tms_idx;
    integer                   trst_idx;
    integer                   tdi_idx;
    integer                   tdo_idx;
    integer                   tap_strap0_idx;
    integer                   tap_strap1_idx;
    integer                   dft_strap0_idx;
    integer                   dft_strap1_idx;
  % endif
  % if enable_usb_wakeup:
    integer                   usb_dp_idx;
    integer                   usb_dn_idx;
    integer                   usb_sense_idx;
  % endif
    pad_type_e [NDioPads-1:0] dio_pad_type;
    pad_type_e [NMioPads-1:0] mio_pad_type;
    scan_role_e [NDioPads-1:0] dio_scan_role;
    scan_role_e [NMioPads-1:0] mio_scan_role;
  } target_cfg_t;

  parameter target_cfg_t DefaultTargetCfg = '{
  % if enable_strap_sampling:
    tck_idx:           0,
    tms_idx:           0,
    trst_idx:          0,
    tdi_idx:           0,
    tdo_idx:           0,
    tap_strap0_idx:    0,
    tap_strap1_idx:    0,
    dft_strap0_idx:    0,
    dft_strap1_idx:    0,
  % endif
  % if enable_usb_wakeup:
    usb_dp_idx:        0,
    usb_dn_idx:        0,
    usb_sense_idx:     0,
  % endif
    dio_pad_type:      {NDioPads{BidirStd}},
    mio_pad_type:      {NMioPads{BidirStd}},
    dio_scan_role:     {NDioPads{NoScan}},
    mio_scan_role:     {NMioPads{NoScan}}
  };

  // Widths of the dense mux vectors aligned to power of two to avoid Xes. Input has two constant
  // options (0, 1) and output has 3 (0, 1, high-Z).
  parameter int AlignedMioInMuxSize  = 2**$clog2(NMioPads + 2);
  parameter int AlignedMioOutMuxSize = 2**$clog2(NMioPeriphOut + 3);

<%
  check_params(n_mio_pads, n_dio_pads, n_mio_periph_in, n_mio_periph_out, mio_periph_ins,
               mio_periph_outs, mio_pad_attr_resvals, dio_pad_attr_resvals, dio_partitions)
  # The pad attrs list has one entry per MIO pad, take the pad names from there.
  mio_pad_names = [name for name, _ in mio_pad_attr_resvals]
  insel_w = n_mio_pads + INSEL_NUM_CONST
  outsel_w = n_mio_periph_out + OUTSEL_NUM_CONST
%>\
  // Legal MIO_PERIPH_INSEL values for each MIO peripheral input. LSB corresponds to lowest index.
  // Includes static options.
  parameter logic [NMioPeriphIn-1:0][NMioPads+1:0] MioPeriphInselLegal = {
% for label, mask in gen_index_label(mio_insel_legal(n_mio_pads, mio_periph_ins))[::-1]:
    ${sv_hex(mask, insel_w)}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Legal MIO_OUTSEL values for each MIO pad. LSB corresponds to lowest index. Includes static
  // options.
  parameter logic [NMioPads-1:0][NMioPeriphOut+2:0] MioOutselLegal = {
% for label, mask in gen_index_label(mio_outsel_legal(mio_pad_names, mio_periph_outs))[::-1]:
    ${sv_hex(mask, outsel_w)}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Width of the MIO_PERIPH_INSEL and MIO_OUTSEL fields.
  parameter int MioInselWidth  = $clog2(NMioPads + 2);
  parameter int MioOutselWidth = $clog2(NMioPeriphOut + 3);

  // Select values of the constant options used for unused index values.
  parameter int unsigned MioInselConst0 = 0;
  parameter int unsigned MioOutselHighZ = 2;

<%
  insel_resvals = list(zip([p["name"] for p in mio_periph_ins], mio_insel_resvals(mio_periph_ins)))
  outsel_resvals = list(zip(mio_pad_names, mio_outsel_resvals(n_mio_pads, mio_periph_outs)))
  insel_field_w = (n_mio_pads + INSEL_NUM_CONST - 1).bit_length()
  outsel_field_w = (n_mio_periph_out + OUTSEL_NUM_CONST - 1).bit_length()
%>\
  // Reset values of the MIO_PERIPH_INSEL CSRs. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][MioInselWidth-1:0] MioPeriphInselResval = {
% for label, val in gen_index_label(insel_resvals)[::-1]:
    ${insel_field_w}'d${val}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Reset values of the MIO_OUTSEL CSRs. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][MioOutselWidth-1:0] MioOutselResval = {
% for label, val in gen_index_label(outsel_resvals)[::-1]:
    ${outsel_field_w}'d${val}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // The select CSRs are external and the primary partition only stores the legal values, as an
  // index into the legal values of each select (bit positions set in MioPeriphInselLegal and
  // MioOutselLegal, counted from the LSB). The selects muxed in the secondary partition are
  // forwarded as these indices through p2s_t, packed into one vector each.
<%
  insel_layout, insel_p2s_w = mio_insel_idx_layout(n_mio_pads, mio_periph_ins)
  outsel_layout, outsel_p2s_w = mio_outsel_idx_layout(mio_pad_names, mio_periph_outs)
%>\
  // Index width of each MIO_PERIPH_INSEL select. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][31:0] MioPeriphInselIdxWidth = {
% for label, width, _ in gen_index_label(insel_layout)[::-1]:
    32'd${width}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Offset of each MIO_PERIPH_INSEL index in p2s_t.mio_periph_insel_idx. Only valid for the
  // peripheral inputs muxed in the secondary partition. LSB corresponds to lowest index.
  parameter logic [NMioPeriphIn-1:0][31:0] MioPeriphInselIdxOffset = {
% for label, _, offset in gen_index_label(insel_layout)[::-1]:
    32'd${offset}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Index width of each MIO_OUTSEL select. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][31:0] MioOutselIdxWidth = {
% for label, width, _ in gen_index_label(outsel_layout)[::-1]:
    32'd${width}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Offset of each MIO_OUTSEL index in p2s_t.mio_outsel_idx. Only valid for the pads muxed in
  // the secondary partition. LSB corresponds to lowest index.
  parameter logic [NMioPads-1:0][31:0] MioOutselIdxOffset = {
% for label, _, offset in gen_index_label(outsel_layout)[::-1]:
    32'd${offset}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Widths of the index vectors in p2s_t, at least 1.
  parameter int P2sInselIdxWidth  = ${insel_p2s_w};
  parameter int P2sOutselIdxWidth = ${outsel_p2s_w};

  // Conversion between select value and index at elaboration time. These functions loop over all
  // select values, so they are only meant for constants.
  parameter int SelValWidth  = (MioInselWidth > MioOutselWidth) ? MioInselWidth : MioOutselWidth;
  parameter int SelMaskWidth = 2**SelValWidth;

  // Index of a legal select value, which is the number of legal values below it.
  // Illegal values must be filtered out by the caller.
  function automatic int unsigned sel_encode(logic [SelMaskWidth-1:0] legal, int unsigned value);
    sel_encode = 0;
    for (int unsigned i = 0; i < SelMaskWidth; i++) begin
      if (i < value && legal[i]) begin
        sel_encode++;
      end
    end
  endfunction

  // Select value of an index.
  // Returns dflt for indices beyond the number of legal values.
  function automatic int unsigned sel_decode(logic [SelMaskWidth-1:0] legal, int unsigned idx,
                                             int unsigned dflt);
    int unsigned rank = 0;
    sel_decode = dflt;
    for (int unsigned i = 0; i < SelMaskWidth; i++) begin
      if (legal[i]) begin
        if (idx == rank) begin
          sel_decode = i;
        end
        rank++;
      end
    end
  endfunction

  // Type to define which partition handles the muxing of a MIO peripheral input.
  typedef enum logic [1:0] {
    MuxPartPrimary   = 2'b01,
    MuxPartSecondary = 2'b10,
    MuxPartBoth      = 2'b11
  } muxing_partition_e;

  // Defines for each MIO peripheral input in which partition the INSEL muxing resides. LSB
  // corresponds to lowest index.
  parameter muxing_partition_e [NMioPeriphIn-1:0] MioPeriphInselPartition = {
% for label, part in gen_index_label(mio_periph_in_partition(mio_periph_ins))[::-1]:
    ${part}${f"  " if loop.last else f", "}${f"// {label}"}
% endfor
  };

  // Whether the source of each MIO_OUTSEL value is in the primary partition. LSB corresponds to
  // lowest index. Includes the static options, which exist in both partitions.
  parameter logic [AlignedMioOutMuxSize-1:0] MioPeriphOutFromPrimary = AlignedMioOutMuxSize'({
<% labels = gen_index_label(mio_outsel_in_primary(mio_periph_outs), OUTSEL_NUM_CONST) %>\
% for label, in_primary in labels[::-1]:
    1'b${int(in_primary)}, // ${label}
% endfor
    ${OUTSEL_NUM_CONST}'b${"1" * OUTSEL_NUM_CONST}  // ${OUTSEL_NUM_CONST - 1}..0: static options
  });

  // Defines for each MIO pad in which partition the OUTSEL muxing resides. LSB corresponds to
  // lowest index.
  parameter logic [NMioPads-1:0] MioPadMuxedInPrimary = {
<% labels = gen_index_label(mio_pad_muxed_in_primary(mio_pad_names, mio_periph_outs)) %>\
% for label, in_primary in labels[::-1]:
    1'b${int(in_primary)}${f"  " if loop.last else f", "}${f"// {label}"}
% endfor
  };

  // Whether any MIO peripheral input is muxed in the primary or secondary partition.
  parameter bit AnyMioInMuxedInPrimary   =
      |(MioPeriphInselPartition & {NMioPeriphIn{MuxPartPrimary}});
  parameter bit AnyMioInMuxedInSecondary =
      |(MioPeriphInselPartition & {NMioPeriphIn{MuxPartSecondary}});

  // Whether any MIO pad is muxed in the primary or secondary partition.
  parameter bit AnyMioPadMuxedInPrimary   = |MioPadMuxedInPrimary;
  parameter bit AnyMioPadMuxedInSecondary = !(&MioPadMuxedInPrimary);

  // Whether the peripheral connected to each DIO pad is in the primary partition. LSB corresponds
  // to lowest index.
  parameter logic [NDioPads-1:0] DioPadSourceInPrimary = {
% for label, in_primary in gen_index_label(dio_pad_source_in_primary(dio_partitions))[::-1]:
    1'b${int(in_primary)}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Reset values of the MIO_PAD_ATTR CSRs defined by the top. LSB corresponds to lowest index.
  parameter pad_attr_t [NMioPads-1:0] MioPadAttrResval = {
% for label, attrs in gen_index_label(mio_pad_attr_resvals)[::-1]:
    ${pad_attr_sv(attrs)}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Reset values of the DIO_PAD_ATTR CSRs defined by the top. LSB corresponds to lowest index.
  parameter pad_attr_t [NDioPads-1:0] DioPadAttrResval = {
% for label, attrs in gen_index_label(dio_pad_attr_resvals)[::-1]:
    ${pad_attr_sv(attrs)}${f"  // {label}" if loop.last else f", // {label}"}
% endfor
  };

  // Wakeup Detector Modes
  typedef enum logic [2:0] {
    Posedge   = 3'b000,
    Negedge   = 3'b001,
    Edge      = 3'b010,
    HighTimed = 3'b011,
    LowTimed  = 3'b100
  } wkup_mode_e;

  // Interface with LC controller
  typedef struct packed {
    logic                  valid;
    logic [NDFTStraps-1:0] straps;
  } dft_strap_test_req_t;

  typedef enum logic [NTapStraps-1:0] {
    FuncSel   = 2'b00,
    LcTapSel  = 2'b01,
    RvTapSel  = 2'b10,
    DftTapSel = 2'b11
  } tap_strap_t;

  // Intra-IP connections
  typedef struct packed {
    logic [NMioPads-1:0] mio_in;
    logic [NDioPads-1:0] dio_to_periph;
    // Selects of the muxes in the secondary partition, as indices into their legal values.
    logic [P2sInselIdxWidth-1:0]  mio_periph_insel_idx;
    logic [P2sOutselIdxWidth-1:0] mio_outsel_idx;
    pinmux_reg2hw_t reg2hw;
  } p2s_t;

  typedef struct packed {
    logic [NMioPeriphOut-1:0] periph_data;
    logic [NMioPeriphOut-1:0] periph_oe;
    logic [NMioPads-1:0] pad_data;
    logic [NMioPads-1:0] pad_oe;
    logic [NDioPads-1:0] periph_to_dio;
    logic [NDioPads-1:0] periph_to_dio_oe;
  } s2p_t;

endpackage : pinmux_pkg
