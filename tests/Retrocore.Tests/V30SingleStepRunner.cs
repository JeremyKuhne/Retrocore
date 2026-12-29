// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Cpu.V30;

namespace Retrocore.Tests;

/// <summary>
///  Runs a V30 capture and compares the core with it clock by clock.
/// </summary>
internal static class V30SingleStepRunner
{
    // These bits of the flags always read as one; the core gives only the flags.
    private const I8086Flags FixedFlags = (I8086Flags)0x7002;

    private const int ClocksAfterEnd = 2;

    /// <summary>
    ///  Runs one test.
    /// </summary>
    /// <param name="bus">The memory, empty but for what an earlier test left.</param>
    /// <param name="test">The test.</param>
    /// <param name="signalsFromStart">Whether the first clock's signals were there before it.</param>
    /// <param name="trace">Takes a line for each clock, or <see langword="null"/>.</param>
    /// <returns>What differs, or <see langword="null"/>.</returns>
    internal static string? Run(I8086TestBus bus, I8086SingleStepTest test, bool signalsFromStart, List<string>? trace = null)
    {
        foreach ((uint address, byte value) in test.Initial.Memory) { bus.Memory[address] = value; }
        V30Processor<I8086TestBus> cpu = new(bus);
        cpu.LoadState(test.Initial.Registers, test.Initial.Queue);
        if (signalsFromStart) { cpu.Signals = test.Clocks[0].Signals; }
        string? failure = null;
        for (int index = 0; index < test.Clocks.Count && failure is null; index++)
        {
            I8086SingleStepClock expected = test.Clocks[index];
            cpu.StepCycle();
            trace?.Add($"{index,3} {cpu.BusState,-4} {cpu.BusCycle,-12} {cpu.BusAddress:X5} {cpu.QueueOperation} {cpu.QueueByte:X2} | {expected.BusState,-4} {expected.BusCycle,-12} {expected.Address & 0xFFFFF:X5} {expected.QueueOperation} {expected.QueueByte:X2} {expected.Signals}");
            failure = Compare(expected, cpu) is { } difference ? $"clock {index}, {difference}" : null;

            // The capture shows a clock's end, by when the inputs were changed for the next.
            cpu.Signals = expected.Signals;
        }

        if (failure is not null) { return failure; }

        // A capture ends in the clock before the last instruction's last step, the results of which may be in its state.
        failure = CompareState(test, cpu);
        for (int clock = 0; clock < ClocksAfterEnd && failure is not null; clock++)
        {
            cpu.StepCycle();
            if (CompareState(test, cpu) is null) { return null; }
        }

        return failure;
    }

    /// <summary>
    ///  Empties the memory that a test used.
    /// </summary>
    /// <param name="bus">The memory.</param>
    /// <param name="test">The test.</param>
    internal static void Clear(I8086TestBus bus, I8086SingleStepTest test)
    {
        foreach ((uint address, byte _) in test.Initial.Memory) { bus.Memory[address] = 0; }
        foreach ((uint address, I8086BusAccess _, ushort _) in bus.Cycles)
        {
            bus.Memory[address] = 0;
            bus.Memory[(address + 1) & 0xF_FFFF] = 0;
        }

        bus.ClearCycles();
    }

    private static string? Compare(I8086SingleStepClock expected, V30Processor<I8086TestBus> cpu)
    {
        I8086QueueOperation operation = cpu.QueueOperation;
        if (expected.QueueOperation != operation) { return $"queue {operation}, expected {expected.QueueOperation}"; }
        if (operation is (I8086QueueOperation.FirstByte or I8086QueueOperation.SubsequentByte) && cpu.QueueByte != expected.QueueByte)
        {
            return $"took ${cpu.QueueByte:X2}, expected ${expected.QueueByte:X2}";
        }

        if (expected.BusState != cpu.BusState) { return $"bus {cpu.BusState}, expected {expected.BusState}"; }
        if (expected.IsLocked != cpu.IsLocked) { return $"locked {cpu.IsLocked}"; }
        if (cpu.IsLastDataClock)
        {
            I8086Segment segment = cpu.Bus.Cycles[^1].Access.Segment;
            return segment != expected.Segment ? $"segment {segment}, expected {expected.Segment}" : null;
        }

        if (expected.BusState != I8086BusState.T1) { return null; }
        if (expected.BusCycle != cpu.BusCycle) { return $"cycle {cpu.BusCycle}, expected {expected.BusCycle}"; }

        // HLT's cycle and the interrupt acknowledges drive no address.
        return expected.BusCycle is I8086BusCycle.Halt or I8086BusCycle.InterruptAcknowledge
            || (expected.Address & 0xF_FFFF) == cpu.BusAddress
                ? null
                : $"address ${cpu.BusAddress:X5}, expected ${expected.Address & 0xF_FFFF:X5}";
    }

    private static string? CompareState(I8086SingleStepTest test, V30Processor<I8086TestBus> cpu)
    {
        I8086Registers expected = test.Final.Registers;
        I8086Registers registers = cpu.Registers;
        I8086Flags mask = (I8086Flags)test.FlagMask;
        registers.Flags = (registers.Flags | FixedFlags) & mask;
        expected.Flags &= mask;
        if (registers != expected) { return Difference(registers, expected); }
        foreach ((uint address, byte value) in test.Final.Memory)
        {
            byte defined = test.SavedFlags is { } saved
                ? address == saved ? (byte)test.FlagMask : address == ((saved + 1) & 0xF_FFFF) ? (byte)(test.FlagMask >> 8) : (byte)0xFF
                : (byte)0xFF;

            if (((cpu.Bus.Memory[address] ^ value) & defined) != 0)
            {
                return $"${address:X5} holds ${cpu.Bus.Memory[address]:X2}, expected ${value:X2}";
            }
        }

        return null;
    }

    private static string Difference(I8086Registers actual, I8086Registers expected)
    {
        (string Name, int Actual, int Expected)[] values =
        [
            ("AX", actual.AX, expected.AX),
            ("CX", actual.CX, expected.CX),
            ("DX", actual.DX, expected.DX),
            ("BX", actual.BX, expected.BX),
            ("SP", actual.SP, expected.SP),
            ("BP", actual.BP, expected.BP),
            ("SI", actual.SI, expected.SI),
            ("DI", actual.DI, expected.DI),
            ("ES", actual.ES, expected.ES),
            ("CS", actual.CS, expected.CS),
            ("SS", actual.SS, expected.SS),
            ("DS", actual.DS, expected.DS),
            ("IP", actual.IP, expected.IP),
            ("flags", (int)actual.Flags, (int)expected.Flags)
        ];

        return string.Join("; ", values
            .Where(value => value.Actual != value.Expected)
            .Select(value => $"{value.Name} is ${value.Actual:X4}, expected ${value.Expected:X4}"));
    }
}
