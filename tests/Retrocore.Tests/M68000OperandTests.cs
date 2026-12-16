// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Cpu.M68000;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The 68000's ext fields parse and encode from the text they format to, so disassembly assembles back to the
///  same bytes.
/// </summary>
[TestClass]
public class M68000OperandTests
{
    private const uint ExtensionAddress = 0xFC0102;

    private static readonly string[] s_classes =
    [
        "all.b", "all.w", "all.l", "data.b", "data.w", "data.l", "memory.b", "memory.w", "memory.l", "control",
        "alterable", "data-alterable", "memory-alterable", "control-alterable", "bit-test", "movem-load",
        "immediate.b", "immediate.w", "immediate.l", "branch", "branch-word", "displacement", "list", "list-reversed"
    ];

    // Extension words that cover signs, both index sizes, the index word's ignored bits and a byte immediate's set
    // high byte.
    private static readonly byte[][] s_extensions =
    [
        [0x00, 0x00, 0x00, 0x00],
        [0x12, 0x34, 0x56, 0x78],
        [0xFF, 0xFE, 0xFF, 0xFC],
        [0x80, 0x00, 0x7F, 0xFF],
        [0x98, 0x80, 0x00, 0x01],
        [0x00, 0x7F, 0x80, 0x00],
        [0x00, 0xFF, 0x00, 0x00]
    ];

    private static readonly M68000ExtensionCodec s_codec = M68000ExtensionCodec.Instance;

    /// <summary>
    ///  Every class's every valid field, with several extension words, formats to text that parses and encodes to
    ///  the same bits and extension words; an index word's bits 8-10, which the 68000 ignores and the text does not
    ///  show, encode as zero.
    /// </summary>
    [TestMethod]
    public void FormattedFieldsEncodeToTheirBytes()
    {
        int checkedCount = 0;
        Span<char> text = stackalloc char[64];
        Span<byte> encoded = stackalloc byte[4];
        foreach (string name in s_classes)
        {
            s_codec.TryGetClass(name, out byte fieldClass).Should().BeTrue(name);
            // An address's bits are its mode and register, a short branch's its displacement; other classes have none.
            uint limit = name is "branch" ? 256u : IsAddress(name) ? 64u : 1u;
            for (uint bits = 0; bits < limit; bits++)
            {
                if (!s_codec.IsValid(fieldClass, bits)) { continue; }
                foreach (byte[] extension in s_extensions)
                {
                    s_codec.TryGetSize(fieldClass, bits, extension, out int size).Should().BeTrue();
                    int length = 0;
                    s_codec.Format(fieldClass, bits, extension, ExtensionAddress, text, ref length);
                    string formatted = text[..length].ToString();
                    string because = $"{name} {bits:X2} {Convert.ToHexString(extension)} as '{formatted}'";

                    s_codec.TryParse(fieldClass, formatted.AsMemory(), out ExtensionOperand operand, out string? error)
                        .Should().BeTrue($"{because}: {error}");

                    s_codec.GetSize(operand).Should().Be(size, because);
                    long value = operand.Expression.IsEmpty ? 0 : Evaluate(operand.Expression.Span);
                    encoded.Clear();
                    s_codec.TryEncode(operand, value, ExtensionAddress, out uint encodedBits, encoded, out error)
                        .Should().BeTrue($"{because}: {error}");

                    encodedBits.Should().Be(bits, because);
                    byte[] expected = extension[..size];
                    if (size == 2 && IsIndexed(name, bits)) { expected[0] &= 0xF8; }
                    encoded[..size].ToArray().Should().Equal(expected, because);
                    checkedCount++;
                }
            }
        }

        checkedCount.Should().BeGreaterThan(1000);
    }

    /// <summary>
    ///  Other spellings the syntax allows: lowercase, <c>SP</c>, an index with no size, a long address with
    ///  <c>.L</c>, and a short address given as the address the 68000 extends it to.
    /// </summary>
    /// <param name="name">The class.</param>
    /// <param name="text">The operand text.</param>
    /// <param name="value">The expression's value.</param>
    /// <param name="bits">The expected opcode bits.</param>
    /// <param name="hex">The expected extension words, in hex.</param>
    [TestMethod]
    [DataRow("all.w", "d3", 0L, 0x03u, "")]
    [DataRow("all.w", "SP", 0L, 0x0Fu, "")]
    [DataRow("all.w", "[sp]+", 0L, 0x1Fu, "")]
    [DataRow("all.w", "- [A2]", 0L, 0x22u, "")]
    [DataRow("all.w", "[ X , A1 , d2 ]", 4L, 0x31u, "2004")]
    [DataRow("all.w", "[X,A1,A2.l]", -4L, 0x31u, "A8FC")]
    [DataRow("all.w", "[Far].L", 0x1234L, 0x39u, "00001234")]
    [DataRow("all.w", "[Low].W", 0xFFFF8000L, 0x38u, "8000")]
    [DataRow("all.w", "[Low].W", 0xFF8000L, 0x38u, "8000")]
    [DataRow("all.w", "[Low].W", -2L, 0x38u, "FFFE")]
    [DataRow("all.w", "[(1,2),A0]", 8L, 0x28u, "0008")]
    [DataRow("all.b", "#Value", -1L, 0x3Cu, "00FF")]
    [DataRow("all.l", "#Value", -1L, 0x3Cu, "FFFFFFFF")]
    [DataRow("immediate.w", "Value", 0xFFFFL, 0u, "FFFF")]
    [DataRow("list", "a7/d0", 0L, 0u, "8001")]
    [DataRow("list-reversed", "D0/A6", 0L, 0u, "8002")]
    [DataRow("list-reversed", "#Mask", 0x0003L, 0u, "C000")]
    [DataRow("branch", "Target", 0xFC0101L, 0xFFu, "")]
    [DataRow("branch", "Target", 0xFC0181L, 0x7Fu, "")]
    [DataRow("branch-word", "Target", 0xFC0000L, 0u, "FEFE")]
    [DataRow("control", "[Target,PC]", 0xFC0100L, 0x3Au, "FFFE")]
    public void OtherSpellingsEncode(string name, string text, long value, uint bits, string hex)
    {
        s_codec.TryGetClass(name, out byte fieldClass).Should().BeTrue();
        s_codec.TryParse(fieldClass, text.AsMemory(), out ExtensionOperand operand, out string? error)
            .Should().BeTrue(error);

        Span<byte> encoded = stackalloc byte[4];
        int size = s_codec.GetSize(operand);
        s_codec.TryEncode(operand, value, ExtensionAddress, out uint encodedBits, encoded, out error)
            .Should().BeTrue(error);

        encodedBits.Should().Be(bits);
        Convert.ToHexString(encoded[..size]).Should().Be(hex);
    }

    /// <summary>
    ///  Text that is malformed, or a mode the class does not allow, is refused when it parses.
    /// </summary>
    /// <param name="name">The class.</param>
    /// <param name="text">The operand text.</param>
    /// <param name="message">The expected diagnostic fragment.</param>
    [TestMethod]
    [DataRow("control", "[A0]+", "cannot take")]
    [DataRow("data-alterable", "A0", "cannot take")]
    [DataRow("data-alterable", "[X,PC]", "cannot take")]
    [DataRow("all.w", "[A0", "Expected a register")]
    [DataRow("all.w", "[A0]-", "Malformed")]
    [DataRow("all.w", "-[X]", "Malformed")]
    [DataRow("all.w", "-[A0]+", "Malformed")]
    [DataRow("all.w", "-[A0].W", "Malformed")]
    [DataRow("all.w", "[D0]", "Malformed")]
    [DataRow("all.w", "[PC]", "Malformed")]
    [DataRow("all.w", "[A1,A0]", "Malformed")]
    [DataRow("all.w", "[X].Q", "Malformed")]
    [DataRow("all.w", "[X,D0]", "Malformed")]
    [DataRow("all.w", "[X,A0,D0.B]", "Malformed")]
    [DataRow("all.w", "[X,A0,Y]", "Malformed")]
    [DataRow("all.w", "[X,A0,D0,D1]", "Malformed")]
    [DataRow("all.w", "#", "Expected an expression")]
    [DataRow("all.w", "", "Expected an operand")]
    [DataRow("list", "D3-D1", "register list")]
    [DataRow("list", "D0/", "register list")]
    [DataRow("list", "#", "Expected an expression")]
    public void MalformedTextIsRefused(string name, string text, string message)
    {
        s_codec.TryGetClass(name, out byte fieldClass).Should().BeTrue();
        s_codec.TryParse(fieldClass, text.AsMemory(), out _, out string? error).Should().BeFalse();
        error.Should().Contain(message);
    }

    /// <summary>
    ///  A value its field cannot hold is refused when it encodes, as a branch that is too far or goes to the next
    ///  instruction, which only a word branch can.
    /// </summary>
    /// <param name="name">The class.</param>
    /// <param name="text">The operand text.</param>
    /// <param name="value">The expression's value.</param>
    /// <param name="message">The expected diagnostic fragment.</param>
    [TestMethod]
    [DataRow("branch", "Target", 0xFC0102L, "BRA.W")]
    [DataRow("branch", "Target", 0xFC0182L, "-128 to 127")]
    [DataRow("branch-word", "Target", 0xFD0102L, "-32768 to 32767")]
    [DataRow("branch", "Target", 0x1_00FC_0100L, "24-bit address space")]
    [DataRow("branch-word", "Target", -2L, "24-bit address space")]
    [DataRow("all.w", "[X,PC]", 0x100_0000L, "24-bit address space")]
    [DataRow("displacement", "X", 0x8000L, "-32768 to 32767")]
    [DataRow("all.w", "[X,A0]", -0x8001L, "-32768 to 32767")]
    [DataRow("all.w", "[X,A0,D0.W]", 0x80L, "-128 to 127")]
    [DataRow("all.w", "[X,PC,D0.W]", 0xFC0000L, "-128 to 127")]
    [DataRow("all.w", "[X].W", 0x1_0000L, "short absolute")]
    [DataRow("all.w", "[X].W", 0xFF7FFFL, "short absolute")]
    [DataRow("all.w", "[X].W", 0xFFFF7FFFL, "short absolute")]
    [DataRow("all.w", "[X].W", -0x8001L, "short absolute")]
    [DataRow("all.w", "[X]", 0x1_0000_0000L, "32 bits")]
    [DataRow("all.b", "#X", 0x1_0000L, "byte immediate")]
    [DataRow("all.b", "#X", -129L, "byte immediate")]
    [DataRow("immediate.w", "X", -0x8001L, "16 bits")]
    [DataRow("immediate.l", "X", 0x1_0000_0000L, "32 bits")]
    [DataRow("list", "#X", 0x1_0000L, "16 bits")]
    public void ValuesOutOfRangeAreRefused(string name, string text, long value, string message)
    {
        s_codec.TryGetClass(name, out byte fieldClass).Should().BeTrue();
        s_codec.TryParse(fieldClass, text.AsMemory(), out ExtensionOperand operand, out string? error)
            .Should().BeTrue(error);

        byte[] encoded = new byte[4];
        s_codec.TryEncode(operand, value, ExtensionAddress, out _, encoded, out error).Should().BeFalse();
        error.Should().Contain(message);
    }

    /// <summary>
    ///  Registers are no symbols; other words are.
    /// </summary>
    [TestMethod]
    public void RegistersAreKnown()
    {
        foreach (string register in (string[])["D0", "d7", "A3", "SP", "sp", "PC"])
        {
            s_codec.IsRegister(register).Should().BeTrue(register);
        }

        foreach (string word in (string[])["D8", "A", "USP", "Label", "D01"])
        {
            s_codec.IsRegister(word).Should().BeFalse(word);
        }
    }

    private static bool IsAddress(string name) =>
        !name.StartsWith("immediate", StringComparison.Ordinal)
            && name is not ("branch" or "branch-word" or "displacement" or "list" or "list-reversed");

    // Only an address's index word has ignored bits.
    private static bool IsIndexed(string name, uint bits) => IsAddress(name) && ((bits >> 3) == 6 || bits == 0b111_011);

    // The hex numbers the codec formats, signed or not.
    private static long Evaluate(ReadOnlySpan<char> text)
    {
        bool negative = text[0] == '-';
        if (negative) { text = text[1..]; }
        text[0].Should().Be('$');
        long value = long.Parse(text[1..], NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        return negative ? -value : value;
    }
}
