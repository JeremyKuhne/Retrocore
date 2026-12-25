// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's native sources for TI's P-Code card (<see cref="Ti99SdkModules"/>): the interpreter in its ROMs, and the
///  UCSD p-System's operating system in its GROMs.
/// </summary>
[TestClass]
public class Ti99PcodeSourceTests
{
    // Of the 4K ROM and the 8K ROM, one after the other, in MAME's ti99_pcode set.
    private const string RomHash = "E4975C369A05A38AE52F1829930F32FCD86F3B42F7F5CD941DF5F6B6BE5E84AC";

    // Of the 6K of each of the eight GROMs, one after the other.
    private const string GromHash = "BCF598A9737F7F4443C62A08C03986E6C7203D155B5D9C2B36104AE7A6660220";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99");

    /// <summary>
    ///  The sources assemble to the card's two ROMs and eight GROMs.
    /// </summary>
    [TestMethod]
    public void TheSourcesMatchTheCard()
    {
        Ti99PcodeCard card = Ti99SdkModules.BuildPcodeCard(Inputs);
        Convert.ToHexString(SHA256.HashData([.. card.DsrRom.Span, .. card.PagedRom.Span])).Should().Be(RomHash);
        byte[] groms = [.. card.Groms.SelectMany(grom => grom.Contents[..Ti99SdkModules.GromSize].ToArray())];
        Convert.ToHexString(SHA256.HashData(groms)).Should().Be(GromHash);
    }

    /// <summary>
    ///  The debugger adds the interpreter's source for a card with its ROMs, and finds an address at <c>&gt;5000</c> in
    ///  the half that is selected, and one in the memory expansion once the interpreter's code is there.
    /// </summary>
    [TestMethod]
    public void DebuggerShowsTheInterpretersSource()
    {
        AssemblyResult interpreter = Ti99SdkModules.AssemblePcodeInterpreter(
            Path.Join(Inputs, Ti99SdkModules.PcodeInterpreterSource));

        Ti99PcodeCard card = Ti99SdkModules.BuildPcodeCard(Inputs);
        DebugInfo debug = Modules(card, out Ti99DebugTarget target);
        using (target)
        {
            debug.Modules.Should().HaveCount(2);
            IDebugModule roms = debug.Modules[0];
            IDebugModule ram = debug.Modules[1];

            const uint Paged = 0x5100;
            roms.Position(target, Paged).Should().BeNull("the card isn't paged in");
            card.WriteCru(Ti99PcodeCard.CardCruBase >> 1, value: true);
            DebugPosition? lower = roms.Position(target, Paged);
            card.WriteCru((Ti99PcodeCard.CardCruBase + 0x80) >> 1, value: true);
            DebugPosition? upper = roms.Position(target, Paged);
            lower.Should().NotBeNull();
            upper.Should().NotBeNull().And.NotBe(lower, "each half has its own code there");

            // The routine that an operation with a unit goes through, copied to the memory expansion.
            uint read = (uint)interpreter.Symbols["UnitRead"];
            ram.Position(target, read).Should().BeNull("the interpreter hasn't started");

            // The image ends with that code, which ends at >357F.
            int offset = interpreter.Sections[0].Bytes.Length - (0x3580 - (int)read);
            ReadOnlySpan<byte> code = interpreter.Sections[0].Bytes.Span.Slice(offset, 8);
            for (int index = 0; index < code.Length; index++) { target.Poke(read + (uint)index, code[index]); }
            ram.Position(target, read).Should().NotBeNull();
        }

        byte[] changed = card.DsrRom.ToArray();
        changed[^1] ^= 0xFF;
        Ti99PcodeCard other = new(
            changed,
            card.PagedRom.Span,
            [.. card.Groms.Select(grom => grom.Contents[..Ti99SdkModules.GromSize].ToArray())]);

        debug = Modules(other, out target);
        using (target) { debug.Modules.Should().BeEmpty("the card has another interpreter"); }
    }

    // A console with zeros for ROMs, the card and the memory expansion, and the sources that the debugger has for them.
    private static DebugInfo Modules(Ti99PcodeCard card, out Ti99DebugTarget target)
    {
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[0x4800]));
        machine.Attach(new Ti99ExpansionBox(card, new Ti99MemoryExpansion()));
        target = new(machine);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        return debug;
    }
}
