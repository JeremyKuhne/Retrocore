// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Hosting;

// The 64's BASIC, for the BASIC thread and the program document. It is the VIC-20's BASIC 2 moved to $A000: NEWSTT
// fetches each statement and GONE starts it, the text pointer before the statement. Every address comes from the SDK's
// assembly of the 64's BASIC, C64/Basic.asm, when it builds the machine's ROM, else from the ROM's symbol
// file, or from BASIC's pointers.
internal sealed partial class C64DebugTarget
{
    private const byte RtiOpcode = 0x40;

    // Whether the last instruction fetched was an RTI: an interrupt taken at GONE returns there, which starts nothing
    // that GONE did not start before the interrupt.
    private bool _returnedFromInterrupt;

    private BasicRom? _basicRom;
    private IReadOnlyDictionary<string, long>? _basicSymbols;

    // The assembly of the 64's BASIC that builds the machine's ROM, for its source modules, and the directory of the
    // sources it was assembled from.
    private AssemblyResult? _basicAssembly;
    private string? _basicSdk;

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Commodore BASIC 2, whose tokens are the PET's BASIC 2's and whose page zero is the VIC-20's but for USR's
    ///   jump.
    ///  </para>
    /// </remarks>
    public override BasicDialect? Basic => BasicDialect.C64Basic;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only while the PLA maps BASIC: its source's module at <c>$A000</c> applies then, and a copy of BASIC that a
    ///   program puts in the RAM there may be a changed one, whose addresses the debugger does not know.
    ///  </para>
    /// </remarks>
    public override BasicRom? BasicRom => BasicPagedIn ? _basicRom : null;

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    public override bool HasBasicSource => _basicRom is not null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The kernal tests RAM a byte at a time from <c>$0400</c> to <c>$A000</c>, about two seconds, before BASIC
    ///   starts.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => 4;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the 6510's port maps BASIC at <c>$A000</c>; with RAM there, anything that runs at <c>$A000</c> is a
    ///   program's, while BASIC's part in the kernal's chip still runs from ROM whenever the kernal is mapped.
    ///  </para>
    /// </remarks>
    public override bool BasicPagedIn => _machine.Bus.Area(0xA000) == C64MemoryArea.Basic;

    /// <inheritdoc/>
    public override bool PressesReturnForPrompt => false;

    /// <inheritdoc/>
    public override int BasicCurrentLine => Word(Symbol("CURLIN"));

    // Whether an address is in BASIC's CHRGET, from CHRGET to its RTS at CHRRTS, in page zero.
    private bool InChrget(ushort address) =>
        _basicSymbols is { } symbols
            && symbols.TryGetValue("CHRGET", out long first)
            && symbols.TryGetValue("CHRRTS", out long last)
            && address >= first
            && address <= last;

    /// <inheritdoc/>
    public override (int Line, int Address)? BasicStatementStart(ushort pc) =>
        !_returnedFromInterrupt && _basicRom is { } rom && pc == rom.Gone
            ? (BasicCurrentLine, BasicTextPointer + 1)
            : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TXTPTR, inside CHRGET in page zero.
    ///  </para>
    /// </remarks>
    public override int BasicTextPointer => Word(Symbol("TXTPTR"));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   This BASIC saves no stack pointer for each statement; at GONE its entries are right above the stack pointer.
    ///  </para>
    /// </remarks>
    public override int BasicStack => BasicLiveStack;

    /// <inheritdoc/>
    public override int BasicLiveStack => 0x0100 + _machine.Processor.Registers.StackPointer + 1;

    /// <inheritdoc/>
    public override int BasicForSize => 18;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   GOSUB pushes its five bytes over the statement fetcher's return address, which RETURN uses.
    ///  </para>
    /// </remarks>
    public override int BasicGosubSize => 7;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   X is the error's number, from 1; ERRTAB holds each message's address, entry X at ERRTAB + 2X - 2, and a
    ///   message's last character has bit 7 set. The kernal's errors, 1 to 9, are reported through the same table,
    ///   which is in BASIC's ROM, read whatever is mapped.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.X;
        if (code == 0 || _basicSymbols?.TryGetValue("ERRTAB", out long table) != true)
        {
            return (code, $"error {code}", false);
        }

        ushort entry = (ushort)(table + (2 * code) - 2);
        ushort message = (ushort)(BasicRomByte(entry) | (BasicRomByte((ushort)(entry + 1)) << 8));
        Span<char> text = stackalloc char[40];
        int length = 0;
        int skipped = 0;
        while (length < text.Length && skipped < 4)
        {
            // BREAK's message ends in a NUL and a shifted space, which the screen shows as nothing and a space.
            byte character = BasicRomByte((ushort)(message + length + skipped));
            if ((character & 0x7F) == 0)
            {
                skipped++;
                continue;
            }

            text[length++] = (char)(character & 0x7F);
            if ((character & 0x80) != 0) { break; }
        }

        // The shifted space after BREAK's NUL is the space before ERROR.
        return (code, $"?{text[..length].TrimEnd(' ')} ERROR", false);
    }

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        PokeWord(Symbol("CURLIN"), line);
        PokeWord(Symbol("TXTPTR"), textPointer);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As STKINI does: the string temporaries are emptied, subscripts allowed, CONT disallowed and the stack reset,
    ///   with a zero over its bottom entry for FNDFOR; then CURLIN marks direct mode and the command loop, MAIN, reads
    ///   a line.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        Poke(Symbol("TEMPPT"), (byte)Symbol("TEMPST"));
        Poke(Symbol("SUBFLG"), 0);
        Poke((ushort)(Symbol("OLDTXT") + 1), 0);
        Poke((ushort)(Symbol("CURLIN") + 1), 0xFF);
        byte stack = (byte)(Symbol("STKEND") - 257);
        Poke((ushort)(0x0101 + stack), 0);
        ProcessorRegisters registers = _machine.Processor.Registers;
        registers.StackPointer = stack;
        registers.ProgramCounter = rom.Prompt;
        _machine.Processor.Registers = registers;
        Stepper.Calls.Reset();
    }

    /// <summary>
    ///  Assembles the SDK's source of the 64's BASIC for the machine's kernal revision and, when it builds the BASIC
    ///  the machine runs, takes BASIC's addresses from it: its page zero, and where it runs statements, stops and
    ///  reports errors. A BASIC that an SDK folder built takes them from the folder's source, and one with no source from
    ///  the ROM's symbol file. A BASIC with none of these gets no BASIC thread.
    /// </summary>
    /// <param name="sdk">The 64's sources' directory.</param>
    internal void SetBasicSymbols(string sdk)
    {
        _basicSdk = sdk;
        _basicAssembly = null;
        _basicSymbols = null;
        _basicRom = null;

        // A live BASIC's names come from the folder that builds it.
        AssemblyResult? basic = FolderSources().Select(source => source.Built).FirstOrDefault(BuildsTheRom);
        if (basic is null && SdkFiles.Exists(Path.Join(sdk, "Basic.asm")))
        {
            basic = C64SdkModules.AssembleBasic(sdk, KernalRevision);
            if (!BuildsTheRom(basic)) { basic = null; }
        }

        basic ??= Listing(sdk, "Basic");
        if (basic is null) { return; }
        _basicAssembly = basic;
        SetBasicSymbols(basic.SymbolsWithHistoricalNames);
    }

    /// <summary>
    ///  Takes the running BASIC's addresses: its page zero, and where it runs statements, stops and reports errors.
    /// </summary>
    /// <param name="symbols">BASIC's symbols at the 64's addresses, with their historical names.</param>
    internal void SetBasicSymbols(IReadOnlyDictionary<string, long> symbols)
    {
        _basicSymbols = symbols;
        _basicRom = BasicRom.From(
            symbols,
            "MAIN",
            run: "RUN",
            resume: "CONT",
            [("STOP", "STOP"), ("END", "END"), ("ENDCON", "ENDCON")]);
    }

    private ushort Symbol(string name) => _basicSymbols?.TryGetValue(name, out long value) == true
        ? (ushort)value
        : throw new InvalidOperationException(
            $"BASIC's {name} is not known without the source of the 64's BASIC, C64/Basic.asm, or the ROM's symbol file.");

    // Whether an assembly of BASIC is the machine's ROM, byte for byte: BASIC's chip at $A000, and its part of the
    // kernal's chip from $E000, whatever the PLA maps now.
    private bool BuildsTheRom(AssemblyResult basic)
    {
        int chipEnd = C64SdkModules.BasicOrigin + C64SdkModules.ChipSize;
        int partEnd = C64SdkModules.BasicEnd(KernalRevision);
        int compared = 0;
        foreach (AssemblySection section in basic.Sections)
        {
            ReadOnlySpan<byte> bytes = section.Bytes.Span;
            for (int offset = 0; offset < bytes.Length; offset++)
            {
                int address = section.Origin + offset;
                bool inKernal = address >= C64SdkModules.KernalChipOrigin && address < partEnd;
                C64Bank? chip = address < chipEnd ? C64Bank.Basic : inKernal ? C64Bank.Kernal : null;

                if (chip is not { } rom) { continue; }
                if (_machine.Bus.PeekRom(rom, (ushort)address) != bytes[offset]) { return false; }
                compared++;
            }
        }

        // Every byte of both parts, none left out.
        return compared == C64SdkModules.ChipSize + partEnd - C64SdkModules.KernalChipOrigin;
    }

    // A byte of BASIC's ROM, whatever the PLA maps at its address now.
    private byte BasicRomByte(ushort address) => _machine.Bus.PeekRom(C64Bank.Basic, address) ?? Peek(address);

    private int Word(ushort address) => Peek(address) | (Peek((ushort)(address + 1)) << 8);

    private void PokeWord(ushort address, int value)
    {
        Poke(address, (byte)value);
        Poke((ushort)(address + 1), (byte)(value >> 8));
    }
}
