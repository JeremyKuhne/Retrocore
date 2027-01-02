// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

// GPL as a processor beside the TMS 9900, once the console's ROM is known to be the one whose interpreter the SDK's
// source is of.
internal sealed partial class Ti99DebugTarget
{

    // Those of them in the console's ROM and in TI BASIC's GROMs.
    private static readonly string[] s_consoleRomNames =
        ["Interpreter::Fetch", "Interpreter::GoTo", "PowerUp", "ExecuteProgram::Statement", "StatementStop"];

    private static readonly string[] s_basicGromNames =
    [
        "ReadCommands::ReadLine", "ShowError", "CommandRun", "CommandContinue", "CommandNew", "DoService::End",
        "DoService::ShowBreak", "DoService::ToCommands", "ScanProgram::LoopIsOpen", "MessageForNextError", "MessageIoError"
    ];

    /// <summary>
    ///  Gets the names that the debugger looks up in the console's ROM and GROMs and in the Extended BASIC cartridge's.
    /// </summary>
    internal static string[] RomNames { get; } =
    [
        "Interpreter::Fetch", "Interpreter::GoTo", "PowerUp", "ExecuteProgram::Statement", "StatementStop",
        "ReadCommands::ReadLine", "ShowError", "CommandRun", "CommandContinue", "CommandNew", "DoService::End",
        "DoService::ShowBreak", "DoService::ToCommands", "ScanProgram::LoopIsOpen", "MessageForNextError", "MessageIoError",
        "Execute::NoClear", "StatementEnd", "NewProgram", "ShowWarning::Found", "StopProgram", "IoMessage",
        "NoProgramLeft::TypeLine", "ShowError::InProgram", "CommandRun::Start", "CommandContinue::GoOn", "ServeRom::Ended",
        "StopAtBreak::KeepPlace"
    ];
    private IReadOnlyList<IDebugProcessor>? _processors;
    private IReadOnlyList<DebugMemoryBank>? _banks;

    /// <summary>
    ///  Gets GPL's view, or null when the console's ROM isn't the one the SDK's source assembles to.
    /// </summary>
    internal GplDebugProcessor? Gpl => Stepper.Gpl;

    /// <summary>
    ///  Gets whether the TMS 9900 is where the GPL interpreter fetches an instruction.
    /// </summary>
    internal bool IsGplFetch => ProgramCounter == Stepper.GplFetch;

    /// <summary>
    ///  Sets the address in GROM the GPL interpreter fetches from next.
    /// </summary>
    internal ushort NextGpl { set => Stepper.GromAddress = value; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The TMS 9900, then <see cref="Gpl"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors => _processors ?? base.Processors;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The GROMs' address space, <c>grom</c>, with <see cref="Gpl"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks => _banks ?? base.Banks;

    // Adds the sources of the console's GROMs and of Extended BASIC's, TI BASIC's and Extended BASIC's hooks and GPL's
    // thread, given the console ROM's assembly and that of Extended BASIC's ROM, or null without its cartridge. They come after the ROMs' sources, so that a name both have, asked for on the TMS 9900's thread, is the
    // ROM's.
    private void AddGroms(DebugInfo debug, string? directory, AssemblyResult rom, AssemblyResult? extendedRom)
    {
        if (Gpl is null)
        {
            GplDebugProcessor gpl = new(this);
            Stepper.WatchGpl(
                gpl,
                (ushort)rom.Symbols["Interpreter::Fetch"],
                (ushort)rom.Symbols["PowerUp"]);

            _processors = [this, gpl];
            _banks = [gpl.Bank];
        }

        Ti99SdkModules.AddMonitor(debug, directory, _machine.Console.Bus.Groms[0].Contents, _model);
        AddBasic(debug, directory, rom);
        if (extendedRom is not null) { AddExtendedBasic(debug, directory, extendedRom, rom); }
    }
}
