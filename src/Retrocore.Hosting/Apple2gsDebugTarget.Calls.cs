// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

// The Toolbox's and GS/OS's calls that programs make.
internal sealed partial class Apple2gsDebugTarget
{
    private const byte JslOpcode = 0x22;
    private const byte JmlOpcode = 0x5C;
    private const byte NarrowIndex = 0x10;

    private static readonly int[] s_gsOsParameters = [2, 4];

    /// <inheritdoc/>
    public override IReadOnlyList<SystemCallSet> SystemCallSets { get; } = [ToolboxCalls.Set, GsOsCalls.Set];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A Toolbox call's number is in X, which the CPU has to be in native mode with 16-bit index registers for.
    ///  </para>
    /// </remarks>
    public override SystemCall? SystemCall(uint address)
    {
        if (Peek(address) != JslOpcode) { return null; }
        return LongOperand(address) switch
        {
            Apple2gsVectors.ToolDispatcher or Apple2gsVectors.ToolDispatcherAfterReturn when WideIndex =>
                new(ToolboxCalls.Set, _machine.Processor.Registers.X),
            Apple2gsVectors.GsOsInline => new(GsOsCalls.Set, (int)Parameter(address, 4, size: 2)),
            Apple2gsVectors.GsOsStack => new(GsOsCalls.Set, (int)Stacked(1, size: 2)),
            _ => null
        };
    }

    /// <inheritdoc/>
    public override string? DescribeSystemCall(uint address)
    {
        if (SystemCall(address) is not { } call) { return null; }
        if (call.Set != GsOsCalls.Set) { return call.Name; }
        uint block = LongOperand(address) == Apple2gsVectors.GsOsInline
            ? Parameter(address, 6, size: 4)
            : Stacked(3, size: 4);

        return GsOsCalls.Describe(call, block, Peek);
    }

    /// <inheritdoc/>
    string? IDebugCallNotes.CallNote(uint address, int? index, bool stopped)
    {
        byte opcode = Peek(address);
        if (opcode is not (JslOpcode or JmlOpcode)) { return null; }
        uint target = LongOperand(address);
        if (opcode == JslOpcode)
        {
            SystemCall? call = target switch
            {
                _ when stopped => SystemCall(address),
                Apple2gsVectors.ToolDispatcher or Apple2gsVectors.ToolDispatcherAfterReturn when index is { } number =>
                    new(ToolboxCalls.Set, number),
                Apple2gsVectors.GsOsInline => SystemCall(address),
                _ => null
            };

            if (call is { } made) { return $"{made.Set.Id} {made.Name}"; }
        }

        return Apple2gsVectors.Name(target);
    }

    /// <inheritdoc/>
    public IReadOnlyList<int> CallParameters(uint address) =>
        Peek(address) == JslOpcode && LongOperand(address) == Apple2gsVectors.GsOsInline ? s_gsOsParameters : [];

    private bool WideIndex =>
        !_machine.Processor.Registers.Emulation && (_machine.Processor.Registers.Status & NarrowIndex) == 0;

    private uint LongOperand(uint address) => Parameter(address, 1, size: 3);

    // Reads a little-endian value past an instruction's start, in its bank.
    private uint Parameter(uint address, int offset, int size)
    {
        uint value = 0;
        for (int index = 0; index < size; index++)
        {
            value |= (uint)Peek((address & 0xFF_0000) | (ushort)(address + offset + index)) << (index * 8);
        }

        return value;
    }

    // Reads a little-endian value a number of bytes above the stack pointer, in bank 0.
    private uint Stacked(int offset, int size)
    {
        uint value = 0;
        for (int index = 0; index < size; index++)
        {
            value |= (uint)Peek((ushort)(_machine.Processor.Registers.StackPointer + offset + index)) << (index * 8);
        }

        return value;
    }
}
