// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Cpu.I8086;
using Retrocore.Cpu.I80186;

namespace Retrocore.Perf;

/// <summary>
///  Measures 80186 clock stepping with a mix of loads, arithmetic, indexed memory, the stack, calls and a
///  string instruction.
/// </summary>
[MemoryDiagnoser]
public class I80186Benchmarks
{
    private const int ClocksPerBatch = 1 << 16;
    private I80186Processor<I8086RamBus>? _cpu;

    /// <summary>
    ///  Loads the workload and checks that it runs.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        // start: MOV BX,$1200 / MOV AX,[BX+4] / ADD AX,BX / MOV [BX+6],AX / PUSH AX / CALL sub / POP AX / ADD BX,2 /
        // MOV SI,$1200 / MOV DI,$2200 / MOV CX,8 / REP MOVSB / JMP start; sub is INC DX / RET.
        byte[] program =
        [
            0xBB, 0x00, 0x12, 0x8B, 0x47, 0x04, 0x03, 0xC3, 0x89, 0x47, 0x06, 0x50, 0xE8, 0x11, 0x00, 0x58, 0x83, 0xC3,
            0x02, 0xBE, 0x00, 0x12, 0xBF, 0x00, 0x22, 0xB9, 0x08, 0x00, 0xF3, 0xA4, 0xEB, 0xE0, 0x42, 0xC3
        ];

        byte[] memory = new byte[1 << 20];
        program.CopyTo(memory, 0x1_0000);
        _cpu = new(new I8086RamBus(memory))
        {
            Registers = new()
            {
                CS = 0x1000,
                DS = 0x2000,
                ES = 0x2000,
                SS = 0x3000,
                SP = 0x0100,
                Flags = I8086Flags.InterruptEnable
            }
        };

        _cpu.Run(ClocksPerBatch);
        if (_cpu.Registers.DX < 100)
        {
            throw new InvalidOperationException("The 80186 workload did not loop.");
        }
    }

    /// <summary>
    ///  Steps the workload, reported per clock.
    /// </summary>
    /// <returns>A value the instructions produced.</returns>
    [Benchmark(OperationsPerInvoke = ClocksPerBatch)]
    public ushort StepCycles()
    {
        I80186Processor<I8086RamBus> cpu = _cpu ?? throw new InvalidOperationException("Benchmark setup was not run.");
        for (int index = 0; index < ClocksPerBatch; index++) { cpu.StepCycle(); }
        return cpu.Registers.DX;
    }
}
