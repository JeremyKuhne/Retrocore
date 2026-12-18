// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;

namespace Retrocore.Tests;

/// <summary>
///  A TMS 9900 on a <see cref="Tms9900TestBus"/> with a program at <see cref="Program"/> and its workspace at
///  <see cref="Workspace"/>, for the core's tests.
/// </summary>
internal sealed class Tms9900TestCore
{
    /// <summary>
    ///  Where the program starts.
    /// </summary>
    public const ushort Program = 0x1000;

    /// <summary>
    ///  Where the workspace is.
    /// </summary>
    public const ushort Workspace = 0x8300;

    /// <summary>
    ///  Initializes a processor at <see cref="Program"/> with its workspace at <see cref="Workspace"/>.
    /// </summary>
    /// <param name="program">The program's words.</param>
    public Tms9900TestCore(params ReadOnlySpan<ushort> program)
    {
        Bus.Load(Program, program);
        Processor = new(Bus)
        {
            Registers = new() { ProgramCounter = Program, WorkspacePointer = Workspace }
        };
    }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public Tms9900TestBus Bus { get; } = new();

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    public Tms9900Processor<Tms9900TestBus> Processor { get; }

    /// <summary>
    ///  Gets or sets the status register.
    /// </summary>
    public ushort Status
    {
        get => Processor.Registers.Status;
        set => Processor.Registers = Processor.Registers with { Status = value };
    }

    /// <summary>
    ///  Gets a workspace register.
    /// </summary>
    /// <param name="register">The register, 0 to 15.</param>
    /// <returns>Its value.</returns>
    public ushort this[int register]
    {
        get => Bus.Word(Workspace + (2 * register));
        set => Bus.Load(Workspace + (2 * register), value);
    }

    /// <summary>
    ///  Runs one step, forgetting the cycles recorded before it.
    /// </summary>
    /// <returns>The step's clocks and memory cycles.</returns>
    public (int Clocks, int Cycles) Step()
    {
        Bus.Clear();
        ulong before = Processor.Clocks;
        Processor.Step();
        return ((int)(Processor.Clocks - before), Bus.Cycles.Count);
    }
}
