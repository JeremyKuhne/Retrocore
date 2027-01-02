// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Cpu.M68030;

namespace Retrocore.Perf;

/// <summary>
///  Measures the 68030 with a mix of loads, stores, arithmetic, a byte copy, calls and a multiply, from its caches and
///  from a Macintosh SE/30's RAM.
/// </summary>
[MemoryDiagnoser]
public class M68030Benchmarks
{
    private const int StepsPerBatch = 1 << 16;
    private M68030Processor<M68030RamBus>? _cpu;

    /// <summary>
    ///  Gets or sets whether the caches are on.
    /// </summary>
    [Params(true, false)]
    public bool Caches { get; set; }

    /// <summary>
    ///  Gets or sets whether the memory management unit translates addresses, each to itself.
    /// </summary>
    [Params(false, true)]
    public bool Translation { get; set; }

    /// <summary>
    ///  Loads the workload and checks that it runs.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        // start: LEA $4000.W,A0 / LEA $5000.W,A1 / MOVEQ #15,D0
        // copy:  MOVE.B (A0)+,(A1)+ / DBRA D0,copy
        //        MOVE.L (8,A0),D1 / ADD.L D1,D2 / MOVE.L D2,(12,A0) / CMP.L D1,D2 / BNE.S over / MOVEQ #1,D3
        // over:  MOVE.L D2,-(A7) / BSR.S sub / MOVE.L (A7)+,D4 / MULU.W #10,D4 / LSR.L #3,D4 / BRA.S start
        // sub:   ADDQ.L #1,D7 / RTS
        byte[] program = Convert.FromHexString(
            "41F8400043F85000700F12D851C8FFFC22280008D4812142000CB481660276012F02610A281FC8FC000AE68C60D252874E75");

        byte[] memory = new byte[1 << 20];
        program.CopyTo(memory, 0x1000);
        _cpu = new(new M68030RamBus(memory))
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                StatusRegister = 0x2700,
                InterruptStackPointer = 0x8000,
                CacheControl = Caches ? 0x2101u : 0,

                // A root pointer that is a page descriptor needs no tables. The pages have 4 KB.
                CpuRootPointer = 0x7FFF_0001_0000_0000,
                TranslationControl = Translation ? 0x80C0_AA00 : 0
            }
        };

        Step();
        if (_cpu.Registers.D7 < 1000)
        {
            throw new InvalidOperationException("The 68030 workload did not loop.");
        }
    }

    /// <summary>
    ///  Steps the workload, reported per instruction.
    /// </summary>
    /// <returns>The clocks so far.</returns>
    [Benchmark(OperationsPerInvoke = StepsPerBatch)]
    public ulong Step()
    {
        M68030Processor<M68030RamBus> cpu = _cpu ?? throw new InvalidOperationException("Benchmark setup was not run.");
        for (int index = 0; index < StepsPerBatch; index++) { cpu.Step(); }
        return cpu.Clocks;
    }
}
