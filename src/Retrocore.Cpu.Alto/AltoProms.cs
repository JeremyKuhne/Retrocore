// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  How the Alto's microcode and constant PROMs hold their words, to read a set of PROM images into the words the
///  engine takes and to write them back.
/// </summary>
/// <remarks>
///  <para>
///   A PROM image is one byte per address, the chip's four outputs in the low four bits; the high four are 0.
///  </para>
///  <para>
///   <b>The microcode.</b> ROM0 is eight 1K x 4 PROMs. The 2K control board's PROM table (drawing 218147, sheet 3, in
///   the plans repository's <c>218094A_CTL2K.pdf</c>, <c>2KCONTR.SIL-10</c>) gives their order: U55 holds bits 0-3,
///   then U64, U65, U63, U53, U60, U61 and U62 bits 28-31; Xerox's labels for them are 0/S to 28/S, and the dumps'
///   files <c>55X.3</c> to <c>62X.3</c> (<see cref="Rom0Files"/>). The board's sheets <c>2KCONTR.SIL-12</c> and
///   <c>-13</c> drive each chip's A9 to A0 with SAD00' to SAD09', the complemented microaddress, bit 0 (the most
///   significant) on A9, so the word for address <c>a</c> is at <c>~a</c>. Each chip's Q0 is its group's most
///   significant bit, in the image's bit 3. The PROMs hold the complement of the control RAM's form (section 8.3):
///   every bit complemented but F1's and F2's high-order bits and LOADL (the dumps, read this way, give microcode whose
///   NEXT fields point near their own addresses, and they agree word for word with the decoded listing kept with the
///   1997 dump).
///  </para>
///  <para>
///   ROM1, on an Alto II with the 2K ROM, is eight more on the same sheets, in the same form: U54 has bits 0-3 and the
///   others four each, in the order U74, U75, U73, U52, U70, U71 and U72 (<see cref="Rom1Files"/>). The dump's are
///   labeled XM51, and its checksum list calls them "XM MESA 5.1".
///  </para>
///  <para>
///   <b>The constants.</b> The constant ROM is four 256 x 4 PROMs, <c>C0</c> holding bits 0-3 to <c>C3</c> holding
///   bits 12-15, addressed by RSELECT and BS (section 2.2), each bit complemented and each group's most significant
///   bit in the image's bit 0. The address lines are not in order: the chip's A0 is RSELECT's low bit, A1 and A2 are
///   BS's high and middle bits, A3 to A6 are RSELECT's four high bits from the low end, and A7 is BS's low bit. Those
///   are read from the dumps, which this reading makes agree with the constants listed with the 1997 dump and with
///   ContrAlto 2's.
///  </para>
///  <para>
///   <b>The Alto I</b> has the same words in smaller chips. Its microcode is 32 256 x 4 PROMs (control sheets 3 and 4
///   of the plans repository's <c>AltoI_Schematics.pdf</c>), four for each group of four bits, which the sheets label
///   with their octal addresses, 0-377 to 1400-1777; the dumps' files are named for the quarter and then the group, so
///   <c>00_23</c> to <c>07_23</c> are the first 400B words. Each chip's low eight address lines are complemented and
///   its data is in the Alto II's form. Its constant ROM is on the memory interface (sheet 3), with the Alto II's
///   address and bit order but not complemented, and the dump holds the Alto II's constants.
///  </para>
/// </remarks>
public static class AltoProms
{
    /// <summary>
    ///  The words in a microcode bank.
    /// </summary>
    public const int MicrocodeWords = 1024;

    /// <summary>
    ///  The words in the constant ROM.
    /// </summary>
    public const int ConstantWords = 256;

    /// <summary>
    ///  The bits of a PROM word that hold the logical microinstruction's complement: all but F1's and F2's high-order
    ///  bits and LOADL.
    /// </summary>
    public const uint MicrocodeComplementedBits = ~AltoMicroinstruction.ControlRamComplementedBits;

    /// <summary>
    ///  Gets the file names of ROM0's eight PROMs in the Alto II XM dump, in bit order: bits 0-3 first.
    /// </summary>
    public static IReadOnlyList<string> Rom0Files { get; } =
        ["55X.3.BIN", "64X.3.BIN", "65X.3.BIN", "63X.3.BIN", "53X.3.BIN", "60X.3.BIN", "61X.3.BIN", "62X.3.BIN"];

    /// <summary>
    ///  Gets the file names of ROM1's eight PROMs in the Alto II XM dump, in bit order: bits 0-3 first.
    /// </summary>
    public static IReadOnlyList<string> Rom1Files { get; } =
    [
        "XM51.U54.BIN",
        "XM51.U74.BIN",
        "XM51.U75.BIN",
        "XM51.U73.BIN",
        "XM51.U52.BIN",
        "XM51.U70.BIN",
        "XM51.U71.BIN",
        "XM51.U72.BIN"
    ];

    /// <summary>
    ///  Gets the file names of the constant ROM's four PROMs in the Alto II XM dump, in bit order: bits 0-3 first.
    /// </summary>
    public static IReadOnlyList<string> ConstantFiles { get; } = ["C0.3.BIN", "C1.3.BIN", "C2.3.BIN", "C3.3.BIN"];

    /// <summary>
    ///  Gets the file names of the constant ROM's four PROMs in the Alto I dump, in bit order: bits 0-3 first.
    /// </summary>
    public static IReadOnlyList<string> AltoIConstantFiles { get; } =
        ["C0_23.BIN", "C1_23.BIN", "C2_23.BIN", "C3_23.BIN"];

    /// <summary>
    ///  Gets the file names of ROM0's 32 PROMs in the Alto I dump: words 0-377B first, in bit order.
    /// </summary>
    public static IReadOnlyList<string> AltoIRom0Files { get; } =
        [.. Enumerable.Range(0, 32).Select(chip => $"{chip >> 3}{chip & 7}_23.BIN")];

    /// <summary>
    ///  Reads a microcode bank from its eight PROM images.
    /// </summary>
    /// <param name="chips">The images in bit order, bits 0-3 first, each <see cref="MicrocodeWords"/> bytes.</param>
    /// <returns>The bank's microinstructions in logical form, by microaddress.</returns>
    public static uint[] MicrocodeFromProms(IReadOnlyList<byte[]> chips)
    {
        Check(chips, count: 8, MicrocodeWords);
        uint[] microcode = new uint[MicrocodeWords];
        for (int address = 0; address < MicrocodeWords; address++)
        {
            int chipAddress = ~address & (MicrocodeWords - 1);
            uint word = 0;
            foreach (byte[] chip in chips)
            {
                word = (word << 4) | (uint)(chip[chipAddress] & 0xF);
            }

            microcode[address] = word ^ MicrocodeComplementedBits;
        }

        return microcode;
    }

    /// <summary>
    ///  Writes a microcode bank as its eight PROM images.
    /// </summary>
    /// <param name="microcode">The microinstructions in logical form, <see cref="MicrocodeWords"/> of them.</param>
    /// <returns>The images in bit order, bits 0-3 first.</returns>
    public static byte[][] MicrocodeToProms(ReadOnlySpan<uint> microcode)
    {
        if (microcode.Length != MicrocodeWords)
        {
            throw new ArgumentException($"A microcode bank is {MicrocodeWords} words.", nameof(microcode));
        }

        byte[][] chips = new byte[8][];
        for (int chip = 0; chip < chips.Length; chip++)
        {
            chips[chip] = new byte[MicrocodeWords];
        }

        for (int address = 0; address < MicrocodeWords; address++)
        {
            int chipAddress = ~address & (MicrocodeWords - 1);
            uint word = microcode[address] ^ MicrocodeComplementedBits;
            for (int chip = 0; chip < chips.Length; chip++)
            {
                chips[chip][chipAddress] = (byte)((word >> (28 - (4 * chip))) & 0xF);
            }
        }

        return chips;
    }

    /// <summary>
    ///  Reads the constant ROM from its four PROM images.
    /// </summary>
    /// <param name="chips">The images in bit order, bits 0-3 first, each <see cref="ConstantWords"/> bytes.</param>
    /// <returns>The constants, by RSELECT and BS (<c>RSELECT &lt;&lt; 3 | BS</c>).</returns>
    public static ushort[] ConstantsFromProms(IReadOnlyList<byte[]> chips)
    {
        Check(chips, count: 4, ConstantWords);
        ushort[] constants = new ushort[ConstantWords];
        for (int address = 0; address < ConstantWords; address++)
        {
            int chipAddress = ConstantChipAddress(address);
            int word = 0;
            foreach (byte[] chip in chips)
            {
                word = (word << 4) | ReverseNibble(chip[chipAddress]);
            }

            constants[address] = (ushort)~word;
        }

        return constants;
    }

    /// <summary>
    ///  Writes the constant ROM as its four PROM images.
    /// </summary>
    /// <param name="constants">The constants by RSELECT and BS, <see cref="ConstantWords"/> of them.</param>
    /// <returns>The images in bit order, bits 0-3 first.</returns>
    public static byte[][] ConstantsToProms(ReadOnlySpan<ushort> constants)
    {
        if (constants.Length != ConstantWords)
        {
            throw new ArgumentException($"The constant ROM is {ConstantWords} words.", nameof(constants));
        }

        byte[][] chips = new byte[4][];
        for (int chip = 0; chip < chips.Length; chip++)
        {
            chips[chip] = new byte[ConstantWords];
        }

        for (int address = 0; address < ConstantWords; address++)
        {
            int chipAddress = ConstantChipAddress(address);
            int word = (ushort)~constants[address];
            for (int chip = 0; chip < chips.Length; chip++)
            {
                chips[chip][chipAddress] = (byte)ReverseNibble(word >> (12 - (4 * chip)));
            }
        }

        return chips;
    }

    /// <summary>
    ///  Reads ROM0 from the Alto II XM dump's files (<see cref="Rom0Files"/>) in a folder.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <returns>ROM0's microinstructions in logical form.</returns>
    public static uint[] ReadRom0(string directory) => MicrocodeFromProms(Read(directory, Rom0Files));

    /// <summary>
    ///  Reads ROM1 from the Alto II XM dump's files (<see cref="Rom1Files"/>) in a folder.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <returns>ROM1's microinstructions in logical form.</returns>
    public static uint[] ReadRom1(string directory) => MicrocodeFromProms(Read(directory, Rom1Files));

    /// <summary>
    ///  Reads the constant ROM from the Alto II XM dump's files (<see cref="ConstantFiles"/>) in a folder.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <returns>The constants, by RSELECT and BS.</returns>
    public static ushort[] ReadConstants(string directory) => ConstantsFromProms(Read(directory, ConstantFiles));

    /// <summary>
    ///  Reads ROM0 from the Alto I dump's files (<see cref="AltoIRom0Files"/>) in a folder.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <returns>ROM0's microinstructions in logical form.</returns>
    public static uint[] ReadAltoIRom0(string directory)
    {
        byte[][] quarters = Read(directory, AltoIRom0Files);
        Check(quarters, count: 32, MicrocodeWords / 4);

        // The Alto II's chips have the two address bits that pick the quarter complemented too.
        byte[][] chips = new byte[8][];
        for (int group = 0; group < chips.Length; group++)
        {
            chips[group] =
                [.. quarters[24 + group], .. quarters[16 + group], .. quarters[8 + group], .. quarters[group]];
        }

        return MicrocodeFromProms(chips);
    }

    /// <summary>
    ///  Reads the constant ROM from the Alto I dump's files (<see cref="AltoIConstantFiles"/>) in a folder.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <returns>The constants, by RSELECT and BS.</returns>
    public static ushort[] ReadAltoIConstants(string directory)
    {
        ushort[] constants = ConstantsFromProms(Read(directory, AltoIConstantFiles));
        for (int i = 0; i < constants.Length; i++)
        {
            constants[i] = (ushort)~constants[i];
        }

        return constants;
    }

    // The chip address of a constant: A0 RSELECT[4], A1 BS[0], A2 BS[1], A3-A6 RSELECT[3] to RSELECT[0], A7 BS[2],
    // numbering each field's bits from its most significant.
    private static int ConstantChipAddress(int address) =>
        ((address & 0x01) << 7)
            | ((address & 0x02) << 1)
            | ((address & 0x04) >> 1)
            | ((address & 0x08) >> 3)
            | ((address & 0xF0) >> 1);

    private static int ReverseNibble(int value) =>
        ((value & 1) << 3) | ((value & 2) << 1) | ((value & 4) >> 1) | ((value & 8) >> 3);

    private static byte[][] Read(string directory, IReadOnlyList<string> files)
    {
        byte[][] chips = new byte[files.Count][];
        for (int i = 0; i < files.Count; i++)
        {
            chips[i] = File.ReadAllBytes(Path.Join(directory, files[i]));
        }

        return chips;
    }

    private static void Check(IReadOnlyList<byte[]> chips, int count, int size)
    {
        ArgumentNullException.ThrowIfNull(chips);
        if (chips.Count != count)
        {
            throw new ArgumentException($"Expected {count} PROM images.", nameof(chips));
        }

        foreach (byte[] chip in chips)
        {
            if (chip is null || chip.Length != size)
            {
                throw new ArgumentException($"Each PROM image is {size} bytes.", nameof(chips));
            }
        }
    }
}
