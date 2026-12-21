// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The mouse's PROM, A32 on the memory address interface board (<c>MADR.A32</c>), built from the board's schematic:
///  it turns two samples of the mouse's encoders into <c>&lt;-MOUSE</c>'s code. It is byte-identical to its dump;
///  <see cref="AltoMouse"/> runs from it.
/// </summary>
/// <remarks>
///  <para>
///   The sheet is the Alto II memory address module's <c>AIM.SIL-1</c> (drawing 217173G, PDF page 5,
///   <c>217173G_AIM.pdf</c> in the plans repository). The mouse's four encoder lines, MX1, MX2, MY1 and MY2 (each axis
///   a two-phase quadrature pair), go to a 74174 (u47a) that samples them as <c>&lt;-MOUSE</c> reads (READMOUSE); a
///   second 74174 (u45a) takes u47a's outputs at the end of the read, so it holds the previous sample. The 3601 (u32a)
///   is addressed, by its pins, with the new and previous samples interleaved: A0 MX1, A1 MX1 before, A2 MX2, A3 MX2
///   before, A4 MY1, A5 MY1 before, A6 MY2, A7 MY2 before. Its outputs O1-O4 drive the bus's bits 12-15 low, so the
///   code on the bus is the outputs complemented, O1 in bit 12.
///  </para>
///  <para>
///   Each axis's pair steps through 00, 01, 11, 10 (line 1 first) and back. A step forward or back between the two
///   samples gives 1 or -1; no change, or a jump of two steps (which can't be told forward from back), gives 0. The
///   code for the two axes' steps is ROM0's dispatch (<c>MrtMouse1</c>-<c>MrtMouse8</c>): 0 nothing, 1 MX back,
///   2 MX forward, 3 MY back, 4 both back, 5 MX forward and MY back, 6 MY forward, 7 MX back and MY forward, 8 both
///   forward. ROM0 adds the MY step to MOUSEX (424B) and the MX step to MOUSEY (425B), so the cable's MY lines are the
///   screen's x and its MX lines y, taking MOUSEX and MOUSEY as the cursor's x and y, which grow right and down
///   (4.4), as their names suggest; the manual gives the mouse no direction, so this is an inference. For code 5
///   ROM0's <c>MrtMouse5</c> adds 2 to MOUSEY, not 1.
///  </para>
/// </remarks>
public static class AltoMouseProm
{
    /// <summary>
    ///  The mouse PROM's file in the Alto II XM dump.
    /// </summary>
    public const string File = "MADR.A32.BIN";

    // The phases in order, as line 1 * 2 + line 2.
    private static ReadOnlySpan<byte> Phases => [0, 1, 3, 2];

    // The code for MX's step (-1, 0, 1) times 3 plus MY's (-1, 0, 1), each plus 1.
    private static ReadOnlySpan<byte> Codes => [4, 1, 7, 3, 0, 6, 5, 2, 8];

    // Spreads bits 3..0 of a sample into even bit positions 0, 2, 4, 6 (bit 3 in position 0).
    private static ReadOnlySpan<byte> Spread =>
        [0x00, 0x40, 0x10, 0x50, 0x04, 0x44, 0x14, 0x54, 0x01, 0x41, 0x11, 0x51, 0x05, 0x45, 0x15, 0x55];

    /// <summary>
    ///  Builds the mouse PROM.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] Build()
    {
        byte[] prom = new byte[256];
        for (int address = 0; address < prom.Length; address++)
        {
            int xStep = Step(Phase(address, 1, 3), Phase(address, 0, 2));
            int yStep = Step(Phase(address, 5, 7), Phase(address, 4, 6));
            int code = Codes[((xStep + 1) * 3) + yStep + 1];
            prom[address] = (byte)(~ReverseNibble(code) & 0xF);
        }

        return prom;
    }

    /// <summary>
    ///  Gets the PROM's address for two samples of the encoder lines.
    /// </summary>
    /// <param name="previous">The previous sample: MX1, MX2, MY1 and MY2 in bits 3 to 0.</param>
    /// <param name="sample">The new sample, the same way.</param>
    /// <returns>The address.</returns>
    public static int Address(int previous, int sample) =>
        Spread[sample & 0xF] | (Spread[previous & 0xF] << 1);

    /// <summary>
    ///  Gets the lines of a quadrature pair at a position: line 1 in bit 1, line 2 in bit 0.
    /// </summary>
    /// <param name="position">The position, any integer.</param>
    /// <returns>The two lines.</returns>
    public static int Lines(int position) => Phases[position & 3];

    /// <summary>
    ///  Gets the code a PROM output gives on the bus's bits 12-15.
    /// </summary>
    /// <param name="output">The PROM's output.</param>
    /// <returns>The code, bit 12 the most significant.</returns>
    public static int BusCode(int output) => ReverseNibble(~output & 0xF);

    private static int Phase(int address, int line1Bit, int line2Bit) =>
        Phases.IndexOf((byte)((((address >> line1Bit) & 1) << 1) | ((address >> line2Bit) & 1)));

    private static int Step(int before, int after) => ((after - before) & 3) switch
    {
        1 => 1,
        3 => -1,
        _ => 0,
    };

    private static int ReverseNibble(int value) =>
        ((value & 1) << 3) | ((value & 2) << 1) | ((value & 4) >> 1) | ((value & 8) >> 3);
}
