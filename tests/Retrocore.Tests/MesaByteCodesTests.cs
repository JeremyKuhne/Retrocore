// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Mesa's byte codes decoded, against the names of ROM1's routines and Xerox's alignment rules.
/// </summary>
[TestClass]
public class MesaByteCodesTests
{
    /// <summary>
    ///  Each code of Xerox's table is a routine of ROM1's at 1400B plus the code, under the same name.
    /// </summary>
    [TestMethod]
    public void NamesAreRom1Routines()
    {
        IReadOnlyDictionary<string, int> labels = AltoSdkMicrocode.AssembleRom1().Labels;
        for (int code = 0; code < 255; code++)
        {
            if (MesaByteCodes.Name((byte)code) is { } name)
            {
                (labels[$"Mesa{name}"] & 0x3FF).Should().Be(0x300 + code, name);
            }
        }

        MesaByteCodes.Name(255).Should().Be("STKUF", "ROM1's name for it is MesaStackUnderflow");
        MesaByteCodes.Name(60).Should().BeNull();
    }

    /// <summary>
    ///  Codes, given as bytes in the order they run, decode to their text and the place of the next.
    /// </summary>
    /// <param name="bytes">The bytes in hexadecimal, from an even place.</param>
    /// <param name="start">The code's place.</param>
    /// <param name="text">Its text.</param>
    /// <param name="next">The next code's place.</param>
    [TestMethod]
    [DataRow("08 30", 0, "LL0", 1)]
    [DataRow("08 30", 1, "LI2", 2)]
    [DataRow("37 C8", 0, "LIB 310B", 2)]
    [DataRow("08 37 C8 00", 1, "LIB 310B", 3)]
    [DataRow("38 00 34 12", 0, "LIW 11064B", 4)]
    [DataRow("08 38 34 12", 1, "LIW 11064B", 4)]
    [DataRow("4A 00 47 02", 0, "RF 2 107B", 4)]
    [DataRow("08 3A 05 00", 1, "LADRB 5", 3)]
    [DataRow("5F 03", 0, "RBL 3", 2)]
    [DataRow("80 00", 0, "J2 2", 1)]
    [DataRow("88 02", 0, "JB 3", 2)]
    [DataRow("00 00 88 FD", 2, "JB 0", 4)]
    [DataRow("89 00 FD FF", 0, "JW 0", 4)]
    [DataRow("9A 00", 0, "JNE9 11B", 1)]
    [DataRow("5D 08", 0, "RFS", 2)]
    [DataRow("3C 00", 0, "? 74B", 1)]
    public void Decodes(string bytes, int start, string text, int next)
    {
        byte[] code = Convert.FromHexString(bytes.Replace(" ", "", StringComparison.Ordinal));
        MesaInstruction decoded = MesaByteCodes.Decode(word => (ushort)(code[word * 2] | (code[(word * 2) + 1] << 8)), start);
        decoded.Text.Should().Be(text);
        decoded.Start.Should().Be(start);
        decoded.Next.Should().Be(next);
        decoded.Target.HasValue.Should().Be(text[0] == 'J');
    }
}
