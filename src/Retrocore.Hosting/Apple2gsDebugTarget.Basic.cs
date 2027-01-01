// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Hosting;

// AppleSoft, which every Apple IIgs ROM has in bank $FF and runs in bank $00, where the language card's switches show
// it at $D000-$F7FF. It is the enhanced IIe's but for double low resolution and the cassette, in emulation mode with the
// direct page and the data bank at 0; the Monitor's screen and keyboard firmware it calls runs in other banks.
internal sealed partial class Apple2gsDebugTarget
{
    // The machine time the firmware has to look at the startup devices, and how often to look at its screen.
    private const double StartupSeconds = 30;
    private const double StartupLookSeconds = 0.1;

    private const string NoStartupDevice = "startup device";

    private readonly AppleSoftInterpreter _appleSoft;

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The SDK has the source of the ROM's Monitor and 80-column firmware, one build of each for each of ROMs 00, 01
    ///   and 03, of its AppleSoft, which is the same in all three, and, for ROMs 01 and 03, of the rest of bank
    ///   <c>$FF</c>, of which ROM 03 has the Memory Manager with the RAM disk, the sound tools and the Apple Desktop Bus
    ///   tools in bank <c>$FC</c>, and AppleTalk in bank <c>$FD</c>. It also has the source of the rest of the Toolbox,
    ///   bank <c>$FE</c>, for both, and of what ROM 03 has of it in banks <c>$FC</c> and <c>$FD</c>, so that all of ROMs
    ///   01 and 03 has a source. The Monitor's, the 80-column firmware's and the slots' code runs in bank <c>$00</c> for
    ///   programs and in bank <c>$FF</c> for the rest of the firmware, so each is a module in both; its symbols name bank
    ///   <c>$00</c>'s first.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string roms = SdkModules.Apple2Directory(directory);
        foreach (Apple2gsRomSource source in Apple2gsRomSource.For(_version, directory))
        {
            string part = Path.GetFileNameWithoutExtension(source.Path);
            AssemblyResult? result = Build(source.Path, source.Bank, path => source.Assemble(path, _version))
                ?? Listing(part, source.Bank, W65C816Isa.Name);

            if (result is null) { continue; }
            if (source.RunsInBank0) { debug.Add(new SourceMapModule(result, Apple2gsMemoryArea.Rom)); }
            debug.Add(new SourceMapModule(result, Apple2gsMemoryArea.Rom, relocation: source.Bank));
        }

        const int FirmwareBank = 0xFF_0000;
        AssemblyResult? basic = Build(SdkModules.AppleSoftPath(directory), FirmwareBank, path => SdkModules.AssembleApple2gsAppleSoft(path))
            ?? Listing("AppleSoft", FirmwareBank, nameof(ProcessorVariant.Wdc65C02));

        if (basic is null) { return; }
        debug.Add(new SourceMapModule(basic, Apple2gsMemoryArea.Rom, collapseSingleStatementMacros: true));
        _appleSoft.SetSource(basic.SymbolsWithHistoricalNames);

        // The build of a part, from the user's source or the SDK's.
        AssemblyResult? Build(string path, int bank, Func<string, AssemblyResult> assemble)
        {
            RomParts parts = new(
                debug,
                SdkModules.Apple2Symbols,
                roms,
                Apple2gsMemoryArea.Rom,
                W65C816Isa.Name,
                first: (_machine.Bus.RomBank(bank >> 16), 0),
                second: default);

            return parts.Build(path, source => (source == path ? _roms?.Assembly(path) : null) ?? assemble(source))();
        }

        // The listing of a part that has no source, from its symbol file.
        AssemblyResult? Listing(string part, int bank, string cpu) => RomListing.Find(
            SdkModules.Apple2Symbols,
            roms,
            part,
            _machine.Bus.RomBank(bank >> 16).Span,
            origin: 0,
            cpu,
            _version switch
            {
                Apple2gsRomVersion.Rom00 => "IIgs0",
                Apple2gsRomVersion.Rom01 => "IIgs1",
                _ => "IIgs3"
            });
    }

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    public override BasicDialect? Basic => BasicDialect.AppleSoft;

    /// <inheritdoc/>
    public override BasicRom? BasicRom => _appleSoft.Rom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Whether bank <c>$00</c> shows the ROM, as it does but for ProDOS, GS/OS and programs in the language card.
    ///  </para>
    /// </remarks>
    public override bool BasicPagedIn => _machine.Bus.ReadArea(SdkModules.AppleSoftOrigin) == Apple2gsMemoryArea.Rom;

    /// <inheritdoc/>
    public override string? BasicAwayMessage =>
        BasicPagedIn ? null : "Applesoft is switched out: another program is running in the language card's RAM.";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Banks <c>$E0</c> to <c>$FF</c> have no program of BASIC's: the Toolbox's and the firmware's code in the
    ///   RAM of <c>$E0</c> and <c>$E1</c> counts as the ROM's.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        address >= 0xE0_0000
            || _machine.Bus.ReadArea(address) == Apple2gsMemoryArea.Rom
            || AppleSoftInterpreter.InCharacterFetch(address);

    /// <inheritdoc/>
    public override double BasicBootSeconds => 60;

    /// <inheritdoc/>
    public override (int Line, int Address)? BasicStatementStart(ushort pc) =>
        _machine.Processor.Registers.ProgramBank == 0 && BasicPagedIn ? _appleSoft.StatementStart(pc) : null;

    /// <inheritdoc/>
    public override int BasicTextPointer => _appleSoft.TextPointer;

    /// <inheritdoc/>
    public override int BasicStack => _appleSoft.Stack;

    /// <inheritdoc/>
    public override int BasicLiveStack => _machine.Processor.Registers.StackPointer + 1;

    /// <inheritdoc/>
    public override int BasicForSize => AppleSoftInterpreter.ForSize;

    /// <inheritdoc/>
    public override int BasicGosubSize => AppleSoftInterpreter.GosubSize;

    /// <inheritdoc/>
    public override (int Code, string Message, bool Handled) BasicError() =>
        _appleSoft.Error((byte)_machine.Processor.Registers.X);

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        W65C816Registers registers = _machine.Processor.Registers;
        _machine.Processor.Registers = registers with
        {
            ProgramCounter = _appleSoft.SetStatement(line, textPointer, registers.ProgramCounter)
        };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A program at INPUT is in the firmware's keyboard code, which runs in native mode in the ROM's banks: AppleSoft
    ///   is not.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        _appleSoft.ClearForPrompt();
        SetEmulationRegisters(rom.Prompt, stackPointer: 0x0100 | AppleSoftInterpreter.EmptyStack);

        Stepper.Calls.Reset();
    }

    /// <summary>
    ///  Runs the machine from power-up to where it starts AppleSoft: with no startup disk the firmware stops, asking for
    ///  one, and Control-Reset goes from there to AppleSoft's prompt.
    /// </summary>
    internal void StartBasic()
    {
        double hertz = Clock.TicksPerSecond.Hertz;
        ulong end = Clock.Ticks + (ulong)(StartupSeconds * hertz);
        ulong look = Clock.Ticks;
        while (Clock.Ticks < end)
        {
            _machine.StepCycle();
            if (!_machine.Processor.IsInstructionBoundary) { continue; }
            if (AtPrompt()) { break; }
            if (Clock.Ticks < look) { continue; }
            look = Clock.Ticks + (ulong)(StartupLookSeconds * hertz);
            if (TextRows(columns: 40).Any(row => row.Contains(NoStartupDevice, StringComparison.OrdinalIgnoreCase)))
            {
                _machine.Reset();
                break;
            }
        }

        Stepper.Forget();
        _appleSoft.Forget();

        bool AtPrompt()
        {
            W65C816Registers registers = _machine.Processor.Registers;
            return registers.ProgramBank == 0 && registers.ProgramCounter == _appleSoft.Rom?.Prompt && BasicPagedIn;
        }
    }
}
