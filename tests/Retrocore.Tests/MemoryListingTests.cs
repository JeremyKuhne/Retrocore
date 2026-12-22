// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Isa;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.M6809;
using Retrocore.Cpu.Tms9900;
using Retrocore.Cpu.W65C816;
using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The targets and names Retrocore Memory's listing gives instruction operands.
/// </summary>
[TestClass]
public sealed class MemoryListingTests
{
    /// <summary>
    ///  The actual inspector request refuses a banked PC set before reading the bank's seam or interpreting pins in
    ///  a linear window. Other sets can still inspect the same storage.
    /// </summary>
    [TestMethod]
    public void InspectorRejectsBankedInstructionSet()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "apple2",
            ["model"] = "iiplus",
            ["controllers"] = false,
            ["sound"] = "off",
            ["bootSeconds"] = 0
        });

        var target = (IDebugTarget)(typeof(DebugSession).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(client.Session) ?? throw new AssertFailedException("No launch target."));

        int reads = 0;
        byte? Peek(ushort address)
        {
            reads++;
            return address switch { 0xFFFE => 0x80, 0xFFFF => 0x00, _ => null };
        }

        DebugMemoryBank bank = new("probe", "Synthetic PC seam", [Apple2MemoryArea.MainRam], [(0xFFFE, 2)],
            Peek, Poke: null, InstructionSet: W65C816Isa.Set);

        var banks = (List<DebugMemoryBank>)target.Banks;
        banks.Add(bank);
        JsonObject request = new()
        {
            ["memoryReference"] = "probe:0xFFFE",
            ["address"] = 0xFFFE,
            ["starts"] = new JsonArray(0xFFFE)
        };

        client.Fails("retro/memory/inspect", request).Should().Contain("banked W65C816");
        client.Fails("retro/memory/map", (JsonObject)request.DeepClone()).Should().Contain("banked W65C816");
        client.Fails("disassemble", new JsonObject
        {
            ["memoryReference"] = "probe:0xFFFE",
            ["instructionCount"] = 1
        }).Should().Contain("banked W65C816");

        reads.Should().Be(0);

        banks[^1] = bank with { InstructionSet = M6502Isa.Get(ProcessorVariant.Wdc65C02) };
        client.Request("retro/memory/inspect", (JsonObject)request.DeepClone()).Object("instruction").String("text").Should().StartWith("BRA");
    }

    /// <summary>
    ///  The memory patch request cannot switch to a banked CPU in its submitted source.
    /// </summary>
    [TestMethod]
    public void MemoryAssemblerRejectsBankedSource()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "apple2",
            ["model"] = "iiplus",
            ["controllers"] = false,
            ["sound"] = "off",
            ["bootSeconds"] = 0
        });

        JsonObject request = new() { ["memoryReference"] = "0x0000", ["address"] = 0x0200, ["line"] = "NOP" };
        client.Request("retro/memory/assemble", (JsonObject)request.DeepClone()).Array("bytes").Should().ContainSingle()
            .Which?.GetValue<int>().Should().Be(0xEA);

        request["line"] = ".cpu W65C816\n    jml $128000";
        client.Fails("retro/memory/assemble", request).Should().Contain("W65C816").And.Contain("machine");
    }

    /// <summary>
    ///  A 6809 direct-page operand is an offset in DP's page: with DP at $12, <c>LDA $34</c> accesses $1234, which
    ///  its label names in place of the $34 the text shows; with the page unknown it names nothing.
    /// </summary>
    [TestMethod]
    public void DirectPageOperandsAreInDpsPage()
    {
        bool decoded = Disassembler.TryDecode([0x96, 0x34], address: 0x3000, M6809Isa.InstructionSet, out DisassembledInstruction load);
        decoded.Should().BeTrue();
        (int? target, int? shown) = ListingOperands.OperandAddress(load, directPage: 0x12);
        (target, shown).Should().Be(((int?)0x1234, (int?)0x34));

        SortedDictionary<int, string> names = new() { [0x1234] = "BUFFER", [0x0034] = "ZERO" };
        string text = ListingOperands.Named(load.ToString(), target, shown, names);
        text.Should().Contain("BUFFER").And.NotContain("$34").And.NotContain("ZERO");

        ListingOperands.OperandAddress(load, directPage: -1).Should().Be(((int?)null, (int?)null));
    }

    /// <summary>
    ///  An absolute W65C816 operand is not a bank-zero reference without DBR; a long operand encodes its bank.
    /// </summary>
    /// <param name="opcode">The absolute or long load opcode.</param>
    /// <param name="expected">The known target, or null when the operand needs DBR.</param>
    [TestMethod]
    [DataRow(0xAD, null)]
    [DataRow(0xAF, 0x345678)]
    public void BankedOperandsDoNotGuessTheDataBank(int opcode, int? expected)
    {
        Disassembler.TryDecode([(byte)opcode, 0x78, 0x56, 0x34], 0x128000, W65C816Isa.Set, out DisassembledInstruction load)
            .Should().BeTrue();

        ListingOperands.OperandAddress(load, directPage: null).Should().Be((expected, expected));
    }

    /// <summary>
    ///  A Z80 restart's target is the address its opcode implies, so <c>RST $08</c> goes to $0008 by its label.
    /// </summary>
    [TestMethod]
    public void RestartsTargetTheirAddress()
    {
        bool decoded = Disassembler.TryDecode([0xCF], address: 0x1000, Z80Isa.InstructionSet, out DisassembledInstruction restart);
        decoded.Should().BeTrue();
        (int? target, int? shown) = ListingOperands.OperandAddress(restart, directPage: null);
        target.Should().Be(0x0008);
        SortedDictionary<int, string> names = new() { [0x0008] = "SYNTAX" };
        ListingOperands.Named(restart.ToString(), target, shown, names).Should().Contain("SYNTAX");
    }

    /// <summary>
    ///  An 8080 restart's text gives its number, as <c>RST 1</c> does for $0008, which the label names in its place.
    /// </summary>
    [TestMethod]
    public void IntelRestartsNameTheirTarget()
    {
        bool decoded = Disassembler.TryDecode([0xCF], address: 0x1000, I8080Isa.InstructionSet, out DisassembledInstruction restart);
        decoded.Should().BeTrue();
        (int? target, int? shown) = ListingOperands.OperandAddress(restart, directPage: null);
        target.Should().Be(0x0008);
        SortedDictionary<int, string> names = new() { [0x0008] = "SYNTAX" };
        string text = ListingOperands.Named(restart.ToString(), target, shown, names);
        text.Should().Be(restart.ToString().Replace(" 1", " SYNTAX", StringComparison.Ordinal), restart.ToString());
    }

    /// <summary>
    ///  A 65C02 bit branch names its destination, the last operand, even where the byte it tests has the same value,
    ///  as <c>BBR0 $12,$0012</c> does.
    /// </summary>
    [TestMethod]
    public void BitBranchesNameTheirDestination()
    {
        InstructionSet set = M6502Isa.Description.InstructionSets["Wdc65C02"];
        bool decoded = Disassembler.TryDecode([0x0F, 0x12, 0x0F], address: 0x0000, set, out DisassembledInstruction branch);
        decoded.Should().BeTrue();
        (int? target, int? shown) = ListingOperands.OperandAddress(branch, directPage: null);
        target.Should().Be(0x0012);
        SortedDictionary<int, string> names = new() { [0x0012] = "DEST" };
        string text = ListingOperands.Named(branch.ToString(), target, shown, names);
        text.Should().EndWith("DEST", branch.ToString()).And.Contain("$12,", branch.ToString());
    }

    /// <summary>
    ///  Each address a 68000 instruction gives has its name, and an immediate or an offset from a register of the same
    ///  value does not.
    /// </summary>
    /// <param name="words">The instruction's words, in hexadecimal.</param>
    /// <param name="expected">The text with names.</param>
    /// <param name="target">The address to go to, or null for none.</param>
    [TestMethod]
    [DataRow("2038016A", "MOVE.L [Ticks].W,D0", 0x016A)]
    [DataRow("23F8016A00010000", "MOVE.L [Ticks].W,[Start]", 0x016A)]
    [DataRow("21F8016A016A", "MOVE.L [Ticks].W,[Ticks].W", 0x016A)]
    [DataRow("31FC016A016A", "MOVE.W #$016A,[Ticks].W", 0x016A)]
    [DataRow("2178016A016A", "MOVE.L [Ticks].W,[$016A,A0]", 0x016A)]
    [DataRow("2168016A016A", "MOVE.L [$016A,A0],[$016A,A0]", null)]
    [DataRow("20388000", "MOVE.L [Top].W,D0", 0xFF8000)]
    [DataRow("203901010000", "MOVE.L [Start],D0", 0x1_0000)]
    [DataRow("203AFFFE", "MOVE.L [Start,PC],D0", 0x1_0000)]
    [DataRow("4EB900010000", "JSR [Start]", 0x1_0000)]
    [DataRow("60FE", "BRA Start", 0x1_0000)]
    [DataRow("2010", "MOVE.L [A0],D0", null)]
    public void M68000OperandsAreNamed(string words, string expected, int? target)
    {
        byte[] bytes = Convert.FromHexString(words);
        Disassembler.TryDecode(bytes, 0x1_0000, M68000Isa.InstructionSet, out DisassembledInstruction move)
            .Should().BeTrue();

        SortedDictionary<int, string> names = new() { [0x016A] = "Ticks", [0x1_0000] = "Start", [0xFF8000] = "Top" };
        ListingOperands.Named(move, directPage: null, names).Should().Be(expected, move.ToString());
        ListingOperands.OperandAddress(move, directPage: null).Target.Should().Be(target);
    }

    /// <summary>
    ///  A TMS 9900 symbolic address has its name, and an indexed one with the same base after it does not.
    /// </summary>
    [TestMethod]
    public void Tms9900OperandsAreNamed()
    {
        byte[] bytes = [0xC8, 0x60, 0x83, 0x00, 0x83, 0x00];
        Disassembler.TryDecode(bytes, 0x6000, Tms9900Isa.InstructionSet, out DisassembledInstruction move)
            .Should().BeTrue();

        SortedDictionary<int, string> names = new() { [0x8300] = "Buffer" };
        ListingOperands.Named(move, directPage: null, names).Should().Be("MOV @Buffer,@$8300(R1)", move.ToString());
    }
}
