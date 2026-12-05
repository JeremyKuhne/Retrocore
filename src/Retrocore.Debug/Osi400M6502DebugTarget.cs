// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Machines.Osi;

namespace Retrocore.Debug;

/// <summary>
///  A Model 400 with a 6502 under the debugger, running OSI's 65A serial monitor, and the H/D/M boot PROM if fitted.
/// </summary>
internal sealed partial class Osi400M6502DebugTarget : Osi400DebugTarget<Mos6502Stepper<Osi400M6502DebugTarget.Core>>
{
    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly Osi400M6502Machine _machine;

    /// <summary>
    ///  Wraps a machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Osi400M6502DebugTarget(Osi400M6502Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), machine.Bus.Peek);
    }

    /// <inheritdoc/>
    public override string ThreadName => "OSI 400 6502";

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override ushort ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter;
        set
        {
            ProcessorRegisters registers = _machine.Processor.Registers;
            registers.ProgramCounter = value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   S is a byte: the stack is page one.
    ///  </para>
    /// </remarks>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack pointer points into page one.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : register.Bits >= 16 ? (int)(value & 0xFFFF) : null;

    /// <inheritdoc/>
    public override (ushort Target, int Length)? CallAt(ushort address) => Peek(address) == JsrOpcode
        ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3)
        : null;

    /// <inheritdoc/>
    public override string? Trap(ushort address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    private protected override string Model => Osi400Launch.M6502;

    /// <inheritdoc/>
    private protected override HardwareRow ModelRow => new(
        "model",
        "OSI Model 400",
        "6502 at 1 MHz",
        HasBootProm
            ? "Ohio Scientific's Superboard, the 414A kit: reset starts the H/D/M boot PROM at $FFA0, which starts the 65A "
                + "serial monitor on any key but H or D."
            : "Ohio Scientific's Superboard, the 414A kit: reset starts the 65A serial monitor at $FE35.");

    /// <inheritdoc/>
    private protected override string PromsValue =>
        HasBootProm ? "65A at $FE00, H/D/M boot at $FF00" : "65A at $FE00 and $FF00";

    private bool HasBootProm => _machine.Bus.Area(Osi400SdkModules.SecondPromOrigin) == Osi400MemoryArea.SecondProm;

    /// <inheritdoc/>
    private protected override IEnumerable<(Func<string, AssemblyResult> Assemble, string Source, Osi400MemoryArea Area, ReadOnlyMemory<byte> Prom)> Proms(
        string folder)
    {
        yield return (
            Osi400SdkModules.Assemble65A,
            Osi400SdkModules.Monitor65ASource,
            Osi400MemoryArea.Prom,
            Prom(Osi400SdkModules.PromOrigin));

        if (HasBootProm)
        {
            yield return (
                Osi400SdkModules.AssembleBoot,
                Osi400SdkModules.BootSource,
                Osi400MemoryArea.SecondProm,
                Prom(Osi400SdkModules.SecondPromOrigin));
        }
    }

    private byte[] Prom(int origin)
    {
        byte[] prom = new byte[Osi400Roms.PromSize];
        for (int index = 0; index < prom.Length; index++) { prom[index] = _machine.Bus.Peek((ushort)(origin + index)); }
        return prom;
    }
}
