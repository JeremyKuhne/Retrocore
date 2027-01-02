// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  An Apple IIgs's side of <see cref="Apple2DiskSkip"/>: the 65C816 while it runs as a 6502, in emulation mode with its
///  banks and direct page 0.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class Apple2gsDiskHost(Apple2gsDebugTarget target) : IApple2DiskHost
{
    private readonly Apple2gsMachine _machine = target.Machine;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => target.Devices.Installed;

    /// <inheritdoc/>
    public ulong Ticks => target.MachineTicks;

    /// <inheritdoc/>
    public double Hertz => target.MachineHertz;

    /// <inheritdoc/>
    public bool IsAtInstruction => _machine.Processor.IsInstructionBoundary
        && !target.IsHeld
        && _machine.Processor.Registers is { Emulation: true, ProgramBank: 0, DataBank: 0, DirectPage: 0 };

    /// <inheritdoc/>
    public ushort ProgramCounter => _machine.Processor.Registers.ProgramCounter;

    /// <inheritdoc/>
    public byte StackPointer => (byte)_machine.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public bool HasCarry => (_machine.Processor.Registers.Status & (byte)StatusRegister.Carry) != 0;

    /// <inheritdoc/>
    public byte Accumulator
    {
        get => (byte)_machine.Processor.Registers.Accumulator;
        set
        {
            W65C816Registers registers = _machine.Processor.Registers;
            _machine.Processor.Registers = registers with
            {
                Accumulator = (ushort)((registers.Accumulator & 0xFF00) | value)
            };
        }
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) => _machine.Bus.Peek(address);

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => ((IApple2SlotHost)_machine.Bus).Write(address, value);
}
