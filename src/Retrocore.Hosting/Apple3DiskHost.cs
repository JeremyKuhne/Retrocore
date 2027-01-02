// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple3;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  An Apple III's side of <see cref="Apple2DiskSkip"/>.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class Apple3DiskHost(Apple3DebugTarget target) : IApple2DiskHost
{
    private readonly Apple3Machine _machine = target.Machine;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => target.Devices.Installed;

    /// <inheritdoc/>
    public ulong Ticks => target.MachineTicks;

    /// <inheritdoc/>
    public double Hertz => target.MachineHertz;

    /// <inheritdoc/>
    public bool IsAtInstruction => target.IsInstructionBoundary && !target.IsHeld;

    /// <inheritdoc/>
    public ushort ProgramCounter => _machine.Processor.Registers.ProgramCounter;

    /// <inheritdoc/>
    public byte StackPointer => _machine.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public bool HasCarry => (_machine.Processor.Registers.Status & StatusRegister.Carry) != 0;

    /// <inheritdoc/>
    public byte Accumulator
    {
        get => _machine.Processor.Registers.Accumulator;
        set
        {
            ProcessorRegisters registers = _machine.Processor.Registers;
            registers.Accumulator = value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) => _machine.Bus.Peek(address);

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => _machine.Bus.Write(address, value);
}
