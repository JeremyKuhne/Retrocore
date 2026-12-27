// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.M6800;
using Retrocore.Hosting;
using Retrocore.Isa;
using Retrocore.Machines.Coleco;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  Per-cycle traces captured on the unoptimized core at 51755fcba.
/// </summary>
[TestClass]
public sealed class M6801ExactnessTests
{
    /// <summary>
    ///  SmartWriter's first second with all six nodes connected, including the first ADAMnet exchanges.
    /// </summary>
    [TestMethod]
    public void AdamBootTrace()
    {
        AdamRoms roms = ColecoSdkModules.BuildAdamRoms(Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"));
        AdamMachine machine = new(roms);
        AdamBus bus = machine.Bus;
        if (bus.DataPack is null || bus.Printer is null || bus.Disk is null || bus.Disk2 is null)
        {
            throw new InvalidOperationException("The six-node boot trace needs every ADAMnet device.");
        }

        IM6801View[] nodes =
        [
            bus.Master,
            bus.Keyboard.Processor,
            bus.DataPack.Processor,
            bus.Printer.Processor,
            bus.Disk.Processor,
            bus.Disk2.Processor
        ];

        using MemoryStream trace = new();
        using BinaryWriter row = new(trace);
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        for (int cycle = 0; cycle < ColecoTiming.ClockHertz; cycle++)
        {
            ulong previous = bus.Master.CycleCount;
            machine.StepCycle();
            if (previous == bus.Master.CycleCount) { continue; }

            row.Write(cycle);
            row.Write(bus.Net.Level);
            foreach (IM6801View node in nodes)
            {
                WriteCycle(row, node);
            }

            hash.AppendData(trace.GetBuffer().AsSpan(0, (int)trace.Position));
            trace.Position = 0;
        }

        TraceId(hash.GetHashAndReset()).Should().Be("8AA3F772D102F082BE0BB386A177A4416293F8010240BD71");
    }

    /// <summary>
    ///  Exercises every documented opcode with randomized RAM, registers and pins, including odd effective addresses.
    /// </summary>
    [TestMethod]
    public void RandomOpcodeTrace()
    {
        Random random = new(6801);
        byte[] memory = new byte[65536];
        M6801TestPins pins = new();
        M6801Microcomputer<RamBus, M6801TestPins> chip = new(new RamBus(memory), pins, []);
        using MemoryStream trace = new();
        using BinaryWriter row = new(trace);
        for (int sample = 0; sample < 16; sample++)
        {
            random.NextBytes(memory);
            foreach (IsaEncoding encoding in M6800Isa.M6801InstructionSet.Encodings)
            {
                pins.Inputs[2] = 3;
                chip.Reset();
                memory[0xFFFE] = 0x40;
                memory[0xFFFF] = 0;
                memory[0x4000] = encoding.OpcodeByte(0);
                chip.Run(5);
                chip.Registers = new()
                {
                    PC = 0x4000,
                    S = (ushort)random.Next(0x10000),
                    X = (ushort)random.Next(0x10000),
                    A = (byte)random.Next(0x100),
                    B = (byte)random.Next(0x100),
                    CC = (byte)random.Next(0x40)
                };

                do
                {
                    pins.Inputs[2] = (byte)random.Next(0x20);
                    chip.StepCycle();
                    WriteCycle(row, chip);
                }
                while (!chip.IsInstructionBoundary);
            }
        }

        TraceId(SHA256.HashData(trace.GetBuffer().AsSpan(0, (int)trace.Position)))
            .Should().Be("61BBA38B7D29C2B94C53199156E52FF0650E489225593B85");
    }

    private static string TraceId(ReadOnlySpan<byte> digest) => Convert.ToHexString(digest[..24]);

    private static void WriteCycle(BinaryWriter row, IM6801View node)
    {
        M6800Registers registers = node.Registers;
        ProcessorCycle cycle = node.LastCycle;
        row.Write(cycle.Number);
        row.Write(cycle.Address);
        row.Write(cycle.Value);
        row.Write((byte)cycle.Operation);
        row.Write(node.FetchedOpcode);
        row.Write(node.IsInstructionBoundary);
        row.Write(node.IsWaiting);
        row.Write(node.IsTakingInterrupt);
        row.Write(node.IsResetting);
        row.Write(node.Mode);
        row.Write(registers.PC);
        row.Write(registers.S);
        row.Write(registers.X);
        row.Write(registers.A);
        row.Write(registers.B);
        row.Write(registers.CC);
        row.Write(node.Peek(3));
        for (ushort address = 8; address <= 0x12; address++)
        {
            row.Write(node.Peek(address));
        }
    }
}
