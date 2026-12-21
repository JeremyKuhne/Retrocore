// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The display control board's PROMs, built from the board's schematics: the horizontal sync generator (A63), the
///  vertical one (A66) and the buffer control (A38). Each is byte-identical to its dump; <see cref="AltoDisplay"/> runs
///  its sync generator from A63 and A66 and computes A38's buffer comparisons directly.
/// </summary>
/// <remarks>
///  <para>
///   The sheets are the display control board's, drawing 216339 revision G (<c>216339G_DISPL.pdf</c> in the plans
///   repository): the block diagram (PDF page 2), "Wakeups" (page 5), "Buffer Control" (page 6) and "Sync Generator
///   875 Line" (page 10); the dumps are the Alto II XM set's. An image is one byte per address, address line An being
///   the address's bit n and the outputs the byte's bits from bit 0, in the order of the chip's output pins (the
///   82S23's B0, the 3601's O1). The board's counters are 9316s, whose output H0 (pin 11) is the most significant bit
///   and H3 (pin 14) the least.
///  </para>
///  <para>
///   <b>The horizontal sync generator, A63</b> (<c>DISPL.A63</c>), a 32 x 8 82S23. A 20.16 MHz oscillator divided by
///   24 clocks it, every 1.19 microseconds, which is 7 cycles of the processor's 170 ns clock (29.4 MHz divided by 5).
///   A0 to A3 are the state, B[1] to B[8], which an N174 (A64) latches from the outputs; A4 is H[1]', the half line's
///   parity. The outputs are the next state: bit 0 is HBLANK, bit 1 HSYN, bits 2-5 the state plus 1 (B[1] in bit 2),
///   bit 6 SCANEND and bit 7 HLCGATE. SCANEND and HLCGATE aren't latched: they are the current state's. So a half line
///   is 16 states, a scan line 32, 224 processor cycles: section 4.1's 38.08 microseconds. HLCGATE, in each half's
///   state 15, counts the half lines (HLC). SCANEND is in state 14 of the half with H[1] = 0, which ends a line; the
///   latched HBLANK is on from that half's state 15 through state 4 of the next (H[1] = 1), 6 states (7.1
///   microseconds, the manual's "approximately 6"), and HSYN from that next half's state 0 through 2. A shown line
///   runs from state 5 of a half with H[1] = 1 to SCANEND in the half after it.
///  </para>
///  <para>
///   <b>The vertical sync generator, A66</b> (<c>DISPL.A66</c>), a 256 x 4 3601, addressed by the half line counter's
///   H[1] to H[128]; its chip selects are H[256] and H[512], so it drives only when both are 0, and its pull-ups give
///   ones otherwise. The counter (A65, A67, A75) counts half lines from 150 to 1899, when H30 A76 (LC') loads 150
///   again: 1,750 half lines, the manual's 875 lines. An N298 (A56) latches two of the outputs at each half line: O2
///   and O4 (VSYNC' and VBLANK' for the field with H[1024] = 0) or O1 and O3 (for H[1024] = 1), all low true, as each
///   half line ends, so each output takes effect a half line after the half line that addresses it. The field with
///   H[1024] = 0 is addressed for blank by half lines 150-215 and for vertical sync by 154-161; the other by half lines
///   1024-1091 and 1029-1036, which address the PROM from 0 (H[1024] isn't an address line). Each field shows 808 half
///   lines, 404 lines (the manual's 808 points vertically in two fields), and the second's sync is half a line later in
///   its field: the interlace. EVENFIELD (page 7) is H[1024] = 0, so the field with H[1024] = 0, whose lines start
///   half a line higher on the screen, is the even field.
///  </para>
///  <para>
///   <b>The buffer control, A38</b> (<c>DISPL.A38</c>), a 256 x 4 3601 that compares the 16-word buffer's read
///   address RA (A0-A3, RA's most significant bit on A0) with its write address WA (A4-A7, the same order). With
///   n = WA - RA (mod 16), the words in the buffer, O4 is MBEMPTY', 0 when n is 0, and O2 is STOPWAKE', 0 when n is 12
///   or more, which stops the display word task's wakeups (4.2's "if the buffer is not full"). O3, 1 when n is 9 or
///   more, isn't connected; O1 is always 1.
///  </para>
/// </remarks>
public static class AltoDisplayProms
{
    /// <summary>
    ///  The horizontal sync generator PROM's file in the Alto II XM dump.
    /// </summary>
    public const string HorizontalFile = "DISPL.A63.BIN";

    /// <summary>
    ///  The vertical sync generator PROM's file in the Alto II XM dump.
    /// </summary>
    public const string VerticalFile = "DISPL.A66.BIN";

    /// <summary>
    ///  The buffer control PROM's file in the Alto II XM dump.
    /// </summary>
    public const string BufferControlFile = "DISPL.A38.BIN";

    /// <summary>
    ///  The horizontal PROM's HBLANK output.
    /// </summary>
    public const int HorizontalBlank = 0x01;

    /// <summary>
    ///  The horizontal PROM's HSYN output.
    /// </summary>
    public const int HorizontalSync = 0x02;

    /// <summary>
    ///  The horizontal PROM's SCANEND output.
    /// </summary>
    public const int ScanEnd = 0x40;

    /// <summary>
    ///  The horizontal PROM's HLCGATE output.
    /// </summary>
    public const int HalfLineGate = 0x80;

    /// <summary>
    ///  The first half line the counter loads.
    /// </summary>
    public const int FirstHalfLine = 150;

    /// <summary>
    ///  The last half line, when LC' loads <see cref="FirstHalfLine"/>.
    /// </summary>
    public const int LastHalfLine = 1899;

    /// <summary>
    ///  The vertical PROM's VSYNC' output for the field with H[1024] = 1, the odd field.
    /// </summary>
    public const int OddVerticalSync = 0x1;

    /// <summary>
    ///  The vertical PROM's VSYNC' output for the even field.
    /// </summary>
    public const int EvenVerticalSync = 0x2;

    /// <summary>
    ///  The vertical PROM's VBLANK' output for the odd field.
    /// </summary>
    public const int OddVerticalBlank = 0x4;

    /// <summary>
    ///  The vertical PROM's VBLANK' output for the even field.
    /// </summary>
    public const int EvenVerticalBlank = 0x8;

    /// <summary>
    ///  The buffer control PROM's STOPWAKE' output.
    /// </summary>
    public const int StopWake = 0x2;

    /// <summary>
    ///  The buffer control PROM's MBEMPTY' output.
    /// </summary>
    public const int BufferEmpty = 0x8;

    /// <summary>
    ///  Builds the horizontal sync generator PROM, A63.
    /// </summary>
    /// <returns>The PROM's 32 bytes.</returns>
    public static byte[] BuildHorizontal()
    {
        byte[] prom = new byte[32];
        for (int address = 0; address < prom.Length; address++)
        {
            int state = address & 0xF;
            bool evenHalf = (address & 0x10) != 0;

            // The latched blank runs from state 15 of the half with H[1] = 0 through state 4 of the next, the sync
            // from that next half's state 0 through 2: these outputs come a state early.
            bool blank = evenHalf ? state >= 14 : state <= 3;
            bool sync = evenHalf ? state == 15 : state <= 1;

            int value = ((state + 1) & 0xF) << 2;
            value |= blank ? HorizontalBlank : 0;
            value |= sync ? HorizontalSync : 0;
            value |= evenHalf && state == 14 ? ScanEnd : 0;
            value |= state == 15 ? HalfLineGate : 0;
            prom[address] = (byte)value;
        }

        return prom;
    }

    /// <summary>
    ///  Builds the vertical sync generator PROM, A66.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildVertical()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            int value = 0xF;

            // The odd field's half lines, 1024 up, address the PROM from 0.
            value &= address <= 1091 - 1024 ? ~OddVerticalBlank : ~0;
            value &= address is >= 1029 - 1024 and <= 1036 - 1024 ? ~OddVerticalSync : ~0;
            value &= address is >= FirstHalfLine and <= 215 ? ~EvenVerticalBlank : ~0;
            value &= address is >= 154 and <= 161 ? ~EvenVerticalSync : ~0;
            prom[address] = (byte)value;
        }

        return prom;
    }

    /// <summary>
    ///  Builds the buffer control PROM, A38.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildBufferControl()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            int read = ReverseNibble(address & 0xF);
            int write = ReverseNibble(address >> 4);
            int words = (write - read) & 0xF;

            int value = 0x1;
            value |= words < 12 ? StopWake : 0;
            value |= words >= 9 ? 0x4 : 0;
            value |= words != 0 ? BufferEmpty : 0;
            prom[address] = (byte)value;
        }

        return prom;
    }

    /// <summary>
    ///  Gets the buffer control PROM's address for a read and a write address.
    /// </summary>
    /// <param name="read">The read address, RA.</param>
    /// <param name="write">The write address, WA.</param>
    /// <returns>The address.</returns>
    public static int BufferControlAddress(int read, int write) =>
        ReverseNibble(read & 0xF) | (ReverseNibble(write & 0xF) << 4);

    private static int ReverseNibble(int value) =>
        ((value & 1) << 3) | ((value & 2) << 1) | ((value & 4) >> 1) | ((value & 8) >> 3);
}
