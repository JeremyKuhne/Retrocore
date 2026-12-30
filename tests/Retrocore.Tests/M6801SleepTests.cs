// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Tests;

/// <summary>
///  Runs an MC6801 that sleeps in the loops its firmware waits in beside one that runs every cycle.
/// </summary>
[TestClass]
public class M6801SleepTests
{
    /// <summary>
    ///  Runs firmware made of random waiting loops and delays, with the timer's and the SCI's interrupts, while the pins
    ///  change at random. What the ports drive is the same in every cycle, and everything else whenever it is looked at.
    /// </summary>
    /// <param name="seed">The seed of the firmware and the changes.</param>
    [TestMethod]
    [Timeout(120_000)]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    [DataRow(5)]
    [DataRow(6)]
    public void SleepingChangesNothing(int seed)
    {
        Random random = new(seed);
        byte[] rom = Firmware(random);
        M6801TestPins sleepingPins = new() { HasCaptureInput = false, ReportSerialInputChanges = true };
        M6801TestPins awakePins = new() { HasCaptureInput = false, ReportSerialInputChanges = true };
        sleepingPins.Inputs[2] = awakePins.Inputs[2] = 0x0E; // Mode 6: port 3 and part of port 4 are a bus.
        M6801SleepBus bus = new();
        M6801Microcomputer<M6801SleepBus, M6801TestPins> sleeping = new(bus, sleepingPins, rom);
        M6801Microcomputer<M6801SleepBus, M6801TestPins> awake = new(new M6801SleepBus(), awakePins, rom);
        sleeping.AllowSleep();
        bus.Forget = sleeping.ForgetLoop;
        sleeping.Reset();
        awake.Reset();

        int slept = 0;
        for (int cycle = 0; cycle < 1_500_000; cycle++)
        {
            if (random.Next(300) == 0) { sleeping.StepCycle(); }
            else { sleeping.StepOrSleep(); }

            awake.StepCycle();
            if (sleepingPins.Outputs[1] != awakePins.Outputs[1] || sleepingPins.Outputs[2] != awakePins.Outputs[2])
            {
                Assert.Fail($"The ports differ in cycle {cycle}.");
            }

            if (random.Next(200) == 0)
            {
                int port = random.Next(3) switch { 0 => 1, 1 => 2, _ => 4 };
                if (port == 2 && random.Next(2) == 0)
                {
                    // P21, which nothing tells of.
                    sleepingPins.Inputs[2] ^= 2;
                    awakePins.Inputs[2] ^= 2;
                }
                else if (port == 2)
                {
                    bool high = random.Next(2) == 0;
                    sleepingPins.SetSerialInput(high);
                    awakePins.SetSerialInput(high);
                }
                else
                {
                    sleepingPins.Inputs[port] = awakePins.Inputs[port] = (byte)random.Next(4);
                }
            }

            if (random.Next(150) == 0)
            {
                if (sleeping.IsAsleep) { slept++; }
                sleeping.CycleCount.Should().Be(awake.CycleCount);
                State(sleeping).Should().Be(State(awake), $"of cycle {cycle}");
                sleeping.CycleCount.Should().Be(awake.CycleCount);
            }
        }

        slept.Should().BeGreaterThan(1000);
    }

    // Loops that wait for port 1's bit 0 to change, each with a delay after it, and an interrupt handler for both sources.
    private static byte[] Firmware(Random random)
    {
        List<byte> code =
        [
            0x8E, 0x00, 0xFF, // LDS #$00FF
            0x86, 0x05, 0x97, 0x10, // LDAA #$05, STAA RMCR: E/128 from the internal clock
            0x86, 0x18, 0x97, 0x11, // LDAA #$18, STAA TRCS: receive, with its interrupt
            0x86, 0x08, 0x97, 0x08, // LDAA #$08, STAA TCSR: the output compare's interrupt
            0x86, 0xF0, 0x97, 0x00, // LDAA #$F0, STAA P1DDR
            0x0E // CLI
        ];

        int start = code.Count;
        for (int loop = 0; loop < 24; loop++)
        {
            int top = code.Count;
            for (int count = random.Next(1, 8); count > 0; count--) { code.AddRange(Instruction(random)); }
            code.AddRange([0x96, 0x02, 0x85, 0x01]); // LDAA P1DATA, BITA #1
            code.AddRange([loop % 2 == 0 ? (byte)0x26 : (byte)0x27, (byte)(top - code.Count - 2)]); // BNE or BEQ to the top
            code.AddRange([0xCE, (byte)random.Next(2), (byte)random.Next(1, 256), 0x09, 0x26, 0xFD]); // LDX #n, DEX, BNE
            code.AddRange([0x86, (byte)random.Next(256), 0x97, 0x02]); // LDAA #n, STAA P1DATA
        }

        code.AddRange([0x7E, (byte)((0xF800 + start) >> 8), (byte)start]); // JMP to the first loop
        int handler = 0xF800 + code.Count;
        code.AddRange(
        [
            0x96, 0x08, 0xDC, 0x09, 0xC3, 0x02, 0x9B, 0xDD, 0x0B, // LDAA TCSR, LDD TIMER, ADDD #667, STD OUTCMP
            0x96, 0x11, 0x96, 0x12, // LDAA TRCS, LDAA RX
            0x7C, 0x00, 0x90, 0x3B // INC $90, RTI
        ]);

        byte[] rom = new byte[0x800];
        code.CopyTo(rom);
        for (int vector = 0x7F0; vector < 0x7FE; vector += 2)
        {
            rom[vector] = (byte)(handler >> 8);
            rom[vector + 1] = (byte)handler;
        }

        rom[0x7FE] = 0xF8;
        return rom;
    }

    private static byte[] Instruction(Random random) => random.Next(16) switch
    {
        0 or 1 => [0xD6, 0x02], // LDAB P1DATA
        2 or 3 => [0x96, 0x03], // LDAA P2DATA
        4 or 5 => [0x96, 0x07], // LDAA P4DATA
        6 => [0xD6, 0x08], // LDAB TCSR
        7 => [0xD6, 0x11], // LDAB TRCS
        8 => [0xB6, 0x02, (byte)random.Next(4)], // LDAA external RAM
        9 => [0xF7, 0x02, (byte)random.Next(4)], // STAB external RAM
        10 => [0x97, (byte)random.Next(0xA0, 0xA4)], // STAA internal RAM
        11 => [0x86, 0x50, 0x97, 0x02], // LDAA #$50, STAA P1DATA
        12 => [0xC6, (byte)random.Next(256)], // LDAB #n
        13 when random.Next(4) == 0 => [0xB6, M6801SleepBus.DeviceAddress >> 8, 0x00], // LDAA the device
        14 when random.Next(4) == 0 => [0x7C, 0x00, 0x91], // INC $91
        15 when random.Next(4) == 0 => [0xD6, 0x0A], // LDAB the counter's low byte
        _ => [0x01] // NOP
    };

    private static string State(M6801Microcomputer<M6801SleepBus, M6801TestPins> chip)
    {
        M6800Registers registers = chip.Registers;
        Cpu.ProcessorCycle last = chip.LastCycle;
        byte[] memory = new byte[0x100];
        for (int address = 0; address < memory.Length; address++) { memory[address] = chip.Peek((ushort)address); }

        return $"{registers.PC:X4} {registers.S:X4} {registers.X:X4} {registers.A:X2} {registers.B:X2} {registers.CC:X2} "
            + $"{chip.IsInstructionBoundary} {chip.FetchedOpcode} {chip.IsTakingInterrupt} {chip.Counter:X4} "
            + $"{last.Operation} {last.Address:X4} {last.Value:X2} {Convert.ToHexString(memory)}";
    }
}
