// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  An 8088 on a test bus, with the debugger's stepper on it.
/// </summary>
internal sealed partial class I8086StepperRig : IDebugMemory
{
    private I8086Stepper<Core> _stepper;

    /// <summary>
    ///  Creates the rig.
    /// </summary>
    /// <param name="bus">The memory and what answers an interrupt.</param>
    /// <param name="registers">The registers to start with.</param>
    public I8086StepperRig(I8086TestBus bus, I8086Registers registers)
    {
        Bus = bus;
        Processor = new(I8086Model.I8088, bus) { Registers = registers };
        _stepper = new(new(Processor), this);
    }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public I8086TestBus Bus { get; }

    /// <summary>
    ///  Gets the 8088.
    /// </summary>
    public I8086Processor<I8086TestBus> Processor { get; }

    /// <summary>
    ///  Gets the stepper.
    /// </summary>
    public ref I8086Stepper<Core> Stepper => ref _stepper;

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    public I8086CallStack Calls => _stepper.Calls;

    /// <summary>
    ///  Gets the address of the instruction the 8088 is at.
    /// </summary>
    public uint Address => I8086Frames.Of(Processor.Registers).ProgramCounter;

    /// <summary>
    ///  Runs an instruction, an interrupt's response, or a clock of a wait for one.
    /// </summary>
    public void Instruction()
    {
        _stepper.Step();
        Finish();
    }

    /// <summary>
    ///  Runs to the end of what has begun.
    /// </summary>
    public void Finish()
    {
        for (int clocks = 0; !_stepper.IsInstructionBoundary && !_stepper.IsIdle; clocks++)
        {
            clocks.Should().BeLessThan(1000);
            _stepper.Step();
        }
    }

    /// <inheritdoc/>
    public byte Peek(uint address) => Bus.Memory[address];

    /// <inheritdoc/>
    public Enum ReadArea(uint address) => DayOfWeek.Monday;
}
