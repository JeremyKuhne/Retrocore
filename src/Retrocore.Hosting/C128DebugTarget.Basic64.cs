// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Hosting;

// C64 mode's BASIC, the 64's BASIC 2 in 251913-01, for the BASIC thread and the program document, as the 64's own
// target follows it (C64DebugTarget.Basic.cs): NEWSTT fetches each statement and GONE starts it, FOR and GOSUB keep
// their entries on the 8502's stack, and the program and its variables are in the RAM the 8502 reaches, bank 0's
// unless the MMU is set otherwise. Every address comes from the SDK's assembly of the 64's BASIC,
// C64/Basic.asm, for the kernal revision the chip holds, when it builds C64 mode's ROM, else
// from the ROM's symbol file.
internal sealed partial class C128DebugTarget
{
    // The entries the 64's BASIC keeps on the 8502's stack: FOR's, and GOSUB's five bytes over the statement fetcher's
    // return address, which RETURN uses.
    private const int Basic64ForSize = 18;
    private const int Basic64GosubSize = 7;

    private BasicRom? _basic64Rom;
    private IReadOnlyDictionary<string, long>? _basic64Symbols;

    // The assembly of the 64's BASIC that builds C64 mode's ROM, for its source modules, and the directory of the
    // sources it was assembled from.
    private AssemblyResult? _basic64Assembly;
    private string? _basic64Sdk;

    /// <summary>
    ///  Assembles the SDK's source of the 64's BASIC for C64 mode's kernal revision and, when it builds C64 mode's
    ///  BASIC, takes its addresses from it. One that an SDK folder builds has them from that folder. Otherwise they are
    ///  from the ROM's symbol file. A BASIC with none of these gets no BASIC thread in C64 mode.
    /// </summary>
    /// <param name="sixtyFour">The 64's sources' directory.</param>
    internal void SetBasic64Symbols(string sixtyFour)
    {
        _basic64Sdk = sixtyFour;
        _basic64Assembly = null;
        _basic64Symbols = null;
        _basic64Rom = null;
        AssemblyResult? basic = RomFolderModules.SourcesOf(_library?.Board).FirstOrDefault(BuildsBasic64)
            ?? Build(() => C64SdkModules.AssembleBasic(sixtyFour, C64KernalRevision));

        if (basic is null || !BuildsBasic64(basic)) { basic = Listing64(sixtyFour, "Basic"); }
        if (basic is null) { return; }

        _basic64Assembly = basic;
        _basic64Symbols = basic.SymbolsWithHistoricalNames;
        _basic64Rom = BasicRom.From(
            _basic64Symbols,
            "MAIN",
            run: "RUN",
            resume: "CONT",
            [("STOP", "STOP"), ("END", "END"), ("ENDCON", "ENDCON")]);
    }

    // The 64's BASIC's error: X is its number, from 1; ERRTAB holds each message's address, entry X at ERRTAB + 2X - 2,
    // and a message's last character has bit 7 set. The kernal's errors, 1 to 9, are reported through the same table.
    private (int Code, string Message, bool Handled) Basic64Error()
    {
        int code = _machine.Processor.Registers.X;
        if (code == 0 || _basic64Symbols?.TryGetValue("ERRTAB", out long table) != true)
        {
            return (code, $"error {code}", false);
        }

        ushort entry = (ushort)(table + (2 * code) - 2);
        ushort message = (ushort)(Basic64RomByte(entry) | (Basic64RomByte((ushort)(entry + 1)) << 8));
        Span<char> text = stackalloc char[40];
        int length = 0;
        int skipped = 0;
        while (length < text.Length && skipped < 4)
        {
            // BREAK's message ends in a NUL and a shifted space, which the screen shows as nothing and a space.
            byte character = Basic64RomByte((ushort)(message + length + skipped));
            if ((character & 0x7F) == 0)
            {
                skipped++;
                continue;
            }

            text[length++] = (char)(character & 0x7F);
            if ((character & 0x80) != 0) { break; }
        }

        return (code, $"?{text[..length].TrimEnd(' ')} ERROR", false);
    }

    // As the 64's STKINI does: the string temporaries emptied, subscripts allowed, CONT disallowed and the stack reset,
    // with a zero over its bottom entry for FNDFOR; then CURLIN marks direct mode and the command loop, MAIN, reads a
    // line.
    private void EnterBasic64Prompt(BasicRom rom)
    {
        BasicPoke(Symbol("TEMPPT"), (byte)Symbol("TEMPST"));
        BasicPoke(Symbol("SUBFLG"), 0);
        BasicPoke((ushort)(Symbol("OLDTXT") + 1), 0);
        BasicPoke((ushort)(Symbol("CURLIN") + 1), 0xFF);
        byte stack = (byte)(Symbol("STKEND") - 257);
        BasicPoke((ushort)(0x0101 + stack), 0);
        ProcessorRegisters registers = _machine.Processor.Registers;
        registers.StackPointer = stack;
        registers.ProgramCounter = rom.Prompt;
        _machine.Processor.Registers = registers;
        Stepper.Calls.Reset();
    }

    // A byte of the 64's BASIC's ROM, from C64 mode's chip whatever is mapped now.
    private byte Basic64RomByte(ushort address) =>
        _machine.Bus.PeekRom(address < 0xC000 ? C128MemoryArea.C64Basic : C128MemoryArea.C64Kernal, address) ?? 0;
}
