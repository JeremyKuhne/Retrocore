// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Perf;

/// <summary>
///  Measures the 64 bus's banked reads and writes, which the PLA decodes: a fixed trace like a program's, of RAM,
///  BASIC and kernal reads, writes to RAM and under the ROMs, and 6510 port writes that switch the banks.
/// </summary>
/// <remarks>
///  <para>
///   The bus has blank ROMs, so it needs no dumps, and the I/O is left out, so the trace times the banking rather
///   than the chips.
///  </para>
/// </remarks>
[MemoryDiagnoser]
public class C64PlaBenchmarks
{
    private const int Accesses = 4096;
    private readonly ushort[] _addresses = new ushort[Accesses];
    private readonly byte[] _values = new byte[Accesses];

    // Which accesses write.
    private readonly bool[] _writes = new bool[Accesses];
    private C64Bus? _bus;

    /// <summary>
    ///  Builds the bus and the trace.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        _bus = new(new C64Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]), VicIIModel.Mos6567R8, SidModel.Mos6581);

        // The port drives the banking lines, BASIC, the kernal and the I/O in, as the kernal sets them.
        _bus.Write(0, 0x2F);
        _bus.Write(1, 0x37);
        Random random = new(64);
        for (int index = 0; index < Accesses; index++)
        {
            int kind = random.Next(100);
            (ushort address, bool write) = kind switch
            {
                // Code and data in RAM, the zero page and stack included.
                < 40 => ((ushort)random.Next(0x0002, 0xA000), false),
                < 55 => ((ushort)random.Next(0x0002, 0xA000), true),

                // BASIC and the kernal, and the RAM under them.
                < 70 => ((ushort)random.Next(0xA000, 0xC000), false),
                < 85 => ((ushort)random.Next(0xE000, 0x10000), false),
                < 99 => ((ushort)(random.Next(2) == 0 ? random.Next(0xA000, 0xC000) : random.Next(0xE000, 0x10000)), true),

                // A port write switching BASIC, the kernal or the I/O out and back.
                _ => ((ushort)1, true)
            };

            _addresses[index] = address;
            _writes[index] = write;
            _values[index] = address == 1 ? (byte)(0x34 + random.Next(4)) : (byte)random.Next(256);
        }

        _values[^1] = 0x37;
        _addresses[^1] = 1;
        _writes[^1] = true;
    }

    /// <summary>
    ///  Runs the trace, reported per access.
    /// </summary>
    /// <returns>The bytes read, summed.</returns>
    [Benchmark(OperationsPerInvoke = Accesses)]
    public int Accessing()
    {
        C64Bus bus = _bus ?? throw new InvalidOperationException("Benchmark setup was not run.");
        ushort[] addresses = _addresses;
        byte[] values = _values;
        bool[] writes = _writes;
        int sum = 0;
        for (int index = 0; index < addresses.Length; index++)
        {
            if (writes[index]) { bus.Write(addresses[index], values[index]); }
            else { sum += bus.Read(addresses[index]); }
        }

        return sum;
    }
}
