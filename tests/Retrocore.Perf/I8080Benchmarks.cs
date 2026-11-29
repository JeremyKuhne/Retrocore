// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Cpu.I8080;

namespace Retrocore.Perf;

/// <summary>
///  Measures 8080 state stepping with a mix like the Z80 benchmark's: loads, stores, arithmetic, the stack, calls and loops.
/// </summary>
[MemoryDiagnoser]
public class I8080Benchmarks
{
    // MVI B,4 (7) / LXI H,$1200 (10) / LXI D,$1300 (10), then four times MOV A,M (7) / ADD B (4) / STAX D (7) /
    // XRI $5A (7) / PUSH PSW (11) / CALL sub (17) / POP PSW (10) / INX H (5) / INX D (5) / DCR B (5) / JNZ (10),
    // then JMP back (10); sub is DCX D (5) / INX D (5) / RET (10).
    private const int StatesPerLoop = 27 + (4 * (88 + 20)) + 10;
    private const int StatesPerBatch = StatesPerLoop * 256;
    private const ushort Stack = 0xF000;
    private I8080Processor<Z80RamBus>? _cpu;

    /// <summary>
    ///  Loads the workload and checks one loop.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        byte[] memory = new byte[0x10000];
        byte[] program =
        [
            0x06, 0x04, 0x21, 0x00, 0x12, 0x11, 0x00, 0x13,
            0x7E, 0x80, 0x12, 0xEE, 0x5A, 0xF5, 0xCD, 0x50, 0x02, 0xF1, 0x23, 0x13, 0x05, 0xC2, 0x08, 0x02,
            0xC3, 0x00, 0x02
        ];

        program.CopyTo(memory, 0x0200);
        byte[] subroutine = [0x1B, 0x13, 0xC9];
        subroutine.CopyTo(memory, 0x0250);
        _cpu = new(new Z80RamBus(memory));
        _cpu.Registers = _cpu.Registers with { PC = 0x0200, SP = Stack };
        _cpu.Run(StatesPerLoop);
        Validate();
    }

    /// <summary>
    ///  Steps whole workload loops, reported per state.
    /// </summary>
    /// <returns>A value the instructions produced.</returns>
    [Benchmark(OperationsPerInvoke = StatesPerBatch)]
    public byte StepCycles()
    {
        I8080Processor<Z80RamBus> cpu = _cpu ?? throw new InvalidOperationException("Benchmark setup was not run.");
        for (int index = 0; index < StatesPerBatch; index++) { cpu.StepCycle(); }
        return cpu.Registers.A;
    }

    /// <summary>
    ///  Checks that the workload ends each loop where it began.
    /// </summary>
    [GlobalCleanup]
    public void Validate()
    {
        I8080Processor<Z80RamBus> cpu = _cpu ?? throw new InvalidOperationException("Benchmark setup was not run.");
        I8080Registers registers = cpu.Registers;
        if (!cpu.IsInstructionBoundary
            || cpu.CycleCount % StatesPerLoop != 0
            || registers.PC != 0x0200
            || registers.SP != Stack
            || registers.B != 0
            || registers.HL != 0x1204
            || registers.DE != 0x1304)
        {
            throw new InvalidOperationException("The 8080 workload did not complete a loop.");
        }
    }
}
