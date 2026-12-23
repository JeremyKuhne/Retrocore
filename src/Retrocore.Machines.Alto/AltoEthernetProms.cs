// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Ethernet board's PROMs, built from the board's schematics: the phase encoder's bit counter (41, "PE2") and
///  outputs (42, "PE1"), and the buffer's word count (49, "AFIFO"). Each is byte-identical to the image kept with the
///  Salto simulator; <see cref="AltoEthernet"/> runs from them.
/// </summary>
/// <remarks>
///  <para>
///   The sheets are the Alto II Ethernet module's, drawing 216323 (<c>216323G_ENET.pdf</c> in the plans repository):
///   "Output S.R. &amp; Phase Encoder" (sheet 17) and "Half Duplex Buffer" (sheet 22). Revision G's scan of sheet 21,
///   "Phase Encoder Control", is faded; <c>AltoIIMaintSchem_1978.pdf</c> has revision F's (PDF page 205). All three are
///   256 x 4 3601s. An image is one byte per address, address line An being the address's bit n and output O1 the byte's
///   bit 0.
///  </para>
///  <para>
///   <b>The phase encoder, 41 and 42</b>, share their address: A0 OUTGO, A1 XDATA, A2 OSDATAG, A3 XCLOCK, and A4 to A7
///   OCNTR0 to OCNTR3, a bit count whose most significant bit is OCNTR0. The transmit clock, one processor cycle,
///   latches the next state. A bit takes two clocks: with XCLOCK 0 the encoder puts the data bit's complement on XDATA,
///   and with XCLOCK 1 it inverts XDATA, so each bit has a transition in its middle, up for a 1. 41 counts the bits,
///   adding 1 with XCLOCK 0. In count 0 with XCLOCK 0, 42 drops O2, which gives the shift register its next word
///   (OSLOAD). While OUTGO is 0 the encoder rests: count 0, XCLOCK and XDATA 0. 42's O3 is XDATA and O4 XCLOCK; its O1,
///   1 at rest and in the second half of count 1, isn't connected.
///  </para>
///  <para>
///   <b>The word count, 49</b>, is addressed by the 16-word buffer's write counter on A0 to A3 and its read counter on
///   A4 to A7, each most significant bit first. With n = write - read (mod 16), the words in the buffer, O1 is BE', 0
///   when n is 0; O2 is BNE' (next to empty), 0 when n is 0 or 1; O3 is BNNE', 0 when n is 0 to 2; and O4 is BF', 0
///   when n is 15, the most it holds.
///  </para>
/// </remarks>
public static class AltoEthernetProms
{
    /// <summary>
    ///  The bit counter PROM's file in the Salto simulator's PROM folder (the plans repository's
    ///  <c>alto-roms/Salto_roms</c>).
    /// </summary>
    public const string BitCountFile = "enet.a41";

    /// <summary>
    ///  The phase encoder output PROM's file in the same folder.
    /// </summary>
    public const string EncoderFile = "enet.a42";

    /// <summary>
    ///  The word count PROM's file in the same folder.
    /// </summary>
    public const string WordCountFile = "enet.a49";

    /// <summary>
    ///  The encoder PROM's OSLOAD' output, low true.
    /// </summary>
    public const int EncoderLoadNot = 0x02;

    /// <summary>
    ///  The encoder PROM's XDATA output.
    /// </summary>
    public const int EncoderData = 0x04;

    /// <summary>
    ///  The encoder PROM's XCLOCK output.
    /// </summary>
    public const int EncoderClock = 0x08;

    /// <summary>
    ///  The word count PROM's BE' output: 0 with the buffer empty.
    /// </summary>
    public const int NotEmpty = 0x01;

    /// <summary>
    ///  The word count PROM's BNE' output: 0 with fewer than two words in the buffer.
    /// </summary>
    public const int TwoOrMore = 0x02;

    /// <summary>
    ///  The word count PROM's BNNE' output: 0 with fewer than three words in the buffer.
    /// </summary>
    public const int ThreeOrMore = 0x04;

    /// <summary>
    ///  The word count PROM's BF' output: 0 with the buffer full.
    /// </summary>
    public const int NotFull = 0x08;

    /// <summary>
    ///  Builds the bit counter PROM, 41.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildBitCount()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            if ((address & 1) != 0)
            {
                bool clock = (address & 8) != 0;
                prom[address] = (byte)Reverse(clock ? Count(address) : Count(address) + 1);
            }
        }

        return prom;
    }

    /// <summary>
    ///  Builds the phase encoder output PROM, 42.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildEncoder()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            bool go = (address & 1) != 0;
            bool data = (address & 2) != 0;
            bool bit = (address & 4) != 0;
            bool clock = (address & 8) != 0;
            int count = Count(address);
            bool newData = go && (clock ? !data : !bit);
            bool load = go && !clock && count == 0;
            bool unconnected = !go || (clock && count == 1);
            int outputs = unconnected ? 1 : 0;
            outputs |= load ? 0 : EncoderLoadNot;
            outputs |= newData ? EncoderData : 0;
            outputs |= go && !clock ? EncoderClock : 0;
            prom[address] = (byte)outputs;
        }

        return prom;
    }

    /// <summary>
    ///  Builds the word count PROM, 49.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildWordCount()
    {
        byte[] prom = new byte[256];
        for (int read = 0; read < 16; read++)
        {
            for (int write = 0; write < 16; write++)
            {
                int words = (write - read) & 15;
                int outputs = words > 0 ? NotEmpty : 0;
                outputs |= words > 1 ? TwoOrMore : 0;
                outputs |= words > 2 ? ThreeOrMore : 0;
                outputs |= words < 15 ? NotFull : 0;
                prom[WordCountAddress(read, write)] = (byte)outputs;
            }
        }

        return prom;
    }

    /// <summary>
    ///  Gets the word count PROM's address for the buffer's two counters.
    /// </summary>
    /// <param name="read">The read counter, 0-15.</param>
    /// <param name="write">The write counter, 0-15.</param>
    /// <returns>The address.</returns>
    public static int WordCountAddress(int read, int write) => (Reverse(read) << 4) | Reverse(write);

    private static int Count(int address) => Reverse(address >> 4);

    private static int Reverse(int value) =>
        ((value & 1) << 3) | ((value & 2) << 1) | ((value & 4) >> 1) | ((value & 8) >> 3);
}
