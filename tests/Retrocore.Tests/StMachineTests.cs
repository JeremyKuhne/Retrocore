// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.AtariST;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST as a machine: how front ends drive it, with a synthetic ROM, and Atari's TOS on it, from reset to the
///  desktop, with its keyboard, mouse and disks.
/// </summary>
[TestClass]
public class StMachineTests
{
    private const uint Screen = 0xF_8000;
    private const int ScreenSize = 32_000;

    /// <summary>
    ///  A short raster and sound workload's bus cycles, PCM and scanned frame match the eager board.
    /// </summary>
    /// <param name="id">The model.</param>
    /// <param name="expected">The trace, audio and picture hashes from the eager implementation.</param>
    [TestMethod]
    [DataRow("atarist", "35F6914B263C1CFA/BA58F718EEF0E5EB/93B352657D85EA34E73E4AF0E6196CE7C1904872FD188BBF48DB682EDEA46A90")]
    [DataRow("megast", "90DFE9D363BDB66C/BA58F718EEF0E5EB/F3115CD482F17087DC0036A1CA61A39C2FDF12C2A7EB5DA939C2C82627AE9DB4")]
    [DataRow("atariste", "5B31932330639FAC/05E8C7B9C67A99BD/F8B1F9383F02E6B96DD9B2B99ABB683D57315E9849B1386A01F2F1D813FB8496")]
    public void RasterProgramTrace(string id, string expected)
    {
        StMachine machine = RasterProgram(id);
        HashingAudioSink audio = new();
        machine.Bus.Audio.Sink = audio;
        ulong hash = HashingAudioSink.Offset;
        while (machine.Clock < 450_000)
        {
            machine.StepQuietly();
            ProcessorCycle cycle = machine.LastCycle;
            Mix(machine.Clock);
            Mix(cycle.Address | ((ulong)cycle.Value << 32) | ((ulong)cycle.Operation << 48));
            Mix((uint)machine.Processor.InterruptLevel);
        }

        machine.Bus.EndBatch();
        machine.Bus.Audio.Flush();
        Assert.AreEqual(expected, $"{hash:X16}/{audio.Hash:X16}/{StBusTests.FrameHash(machine.Bus)}");

        void Mix(ulong value) => hash = (hash ^ value) * 0x0000_0100_0000_01B3;
    }

    /// <summary>
    ///  Sommarhack's PAL raster has room for six PSG writes and eight wait clocks in each 512-clock line.
    /// </summary>
    /// <param name="id">The board model.</param>
    /// <param name="fast">Whether to use the Mega STE's uncached 16 MHz CPU mode.</param>
    [TestMethod]
    [DataRow("atarist", false)]
    [DataRow("megast", false)]
    [DataRow("atariste", false)]
    [DataRow("megaste", false)]
    [DataRow("megaste", true)]
    public void SommarhackRasterTemplateFitsOnePalLine(string id, bool fast)
    {
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        byte[] rom = new byte[model.TosSize];
        BinaryPrimitives.WriteUInt32BigEndian(rom, 0x8000);
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), model.TosAddress + 0x10);
        ReadOnlySpan<byte> prefix =
        [
            0x20, 0x3C, 0x08, 0x00, 0x0B, 0x00, // MOVE.L #$08000B00,D0
            0x22, 0x3C, 0x09, 0x00, 0x07, 0x00, // MOVE.L #$09000700,D1
            0x24, 0x3C, 0x0A, 0x00, 0x0D, 0x00, // MOVE.L #$0A000D00,D2
        ];

        ReadOnlySpan<byte> writes =
        [
            0x48, 0xF8, 0x00, 0x07, 0x88, 0x00, // MOVEM.L D0-D2,[$8800]
            0x31, 0xC2, 0x82, 0x40              // MOVE.W D2,[$8240]
        ];

        prefix.CopyTo(rom.AsSpan(0x10));
        int startOffset = 0x10 + prefix.Length;
        writes.CopyTo(rom.AsSpan(startOffset));
        int endOffset = startOffset + writes.Length + 114 * 2;
        for (int offset = startOffset + writes.Length; offset <= endOffset; offset += 2)
        {
            BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(offset), 0x4E71); // NOP
        }

        StMachine eager = Prepare();
        StMachine batched = Prepare();
        ulong end = eager.Clock + 512;
        while (eager.Clock < end) { eager.Step(); }
        batched.RunTo(end);
        foreach (StMachine machine in new[] { eager, batched })
        {
            Assert.AreEqual(end, machine.Clock);
            Assert.IsTrue(machine.Processor.IsInstructionBoundary);
            Assert.AreEqual(model.TosAddress + (uint)endOffset, machine.Processor.Registers.ProgramCounter);
            Assert.AreEqual(0x0D, machine.Peek(0xFF_8800), "the last volume write through the mirrors reached the PSG");
        }

        StMachine Prepare()
        {
            StMachine machine = new(model, rom, new byte[StKeyboard.RomSize]);
            machine.StepInstruction();
            machine.Bus.WriteByte(0xFF_820A, 2);
            if (fast) { machine.Bus.WriteByte(0xFF_8E21, 2); }
            for (int instruction = 0; instruction < 3; instruction++) { machine.StepInstruction(); }
            Assert.AreEqual(model.TosAddress + (uint)startOffset, machine.Processor.Registers.ProgramCounter);
            return machine;
        }
    }

    /// <summary>
    ///  Batches of steps preserve the state visible between calls, including the picture and sound.
    /// </summary>
    /// <param name="id">The model.</param>
    [TestMethod]
    [DataRow("atarist")]
    [DataRow("megast")]
    [DataRow("atariste")]
    [DataRow("megaste")]
    public void BatchesMatchSteps(string id)
    {
        StMachine eager = RasterProgram(id);
        StMachine batched = RasterProgram(id);
        HashingAudioSink eagerAudio = new();
        HashingAudioSink batchedAudio = new();
        eager.Bus.Audio.Sink = eagerAudio;
        batched.Bus.Audio.Sink = batchedAudio;
        Random random = new(481);
        while (eager.Clock < 450_000)
        {
            int count = random.Next(1, 1500);
            for (int step = 0; step < count; step++) { eager.Step(); }
            batched.RunSteps(count);
            Assert.AreEqual(eager.Clock, batched.Clock);
            Assert.AreEqual(eager.LastCycle, batched.LastCycle);
            Assert.AreEqual(eager.Processor.InterruptLevel, batched.Processor.InterruptLevel);
            Assert.AreEqual(eager.Bus.InterruptClock, batched.Bus.InterruptClock);
            Assert.AreEqual(eager.Bus.MemoryController.VideoAddress, batched.Bus.MemoryController.VideoAddress);
        }

        eager.Bus.Audio.Flush();
        batched.Bus.Audio.Flush();
        Assert.AreEqual(eagerAudio.Hash, batchedAudio.Hash);
        Assert.AreEqual(StBusTests.FrameHash(eager.Bus), StBusTests.FrameHash(batched.Bus));
    }

    /// <summary>
    ///  Clock-bounded <see cref="StMachine.Run"/> and <see cref="StMachine.RunTo"/> batches match eager stepping across
    ///  zero, already-past, sub-step and multi-line budgets.
    /// </summary>
    /// <param name="id">The model.</param>
    [TestMethod]
    [DataRow("atarist")]
    [DataRow("megast")]
    [DataRow("stacy")]
    [DataRow("atariste")]
    [DataRow("megaste")]
    public void ClockBatchesMatchSteps(string id)
    {
        StMachine eager = RasterProgram(id);
        StMachine batched = RasterProgram(id);
        if (eager.Bus.Accelerator is not null)
        {
            eager.Bus.WriteByte(0xFF_8E01, 0x14);
            eager.Bus.WriteByte(0xFF_8E0D, 0x60);
            batched.Bus.WriteByte(0xFF_8E01, 0x14);
            batched.Bus.WriteByte(0xFF_8E0D, 0x60);
        }

        HashingAudioSink eagerAudio = new();
        HashingAudioSink batchedAudio = new();
        eager.Bus.Audio.Sink = eagerAudio;
        batched.Bus.Audio.Sink = batchedAudio;

        batched.Run(0);
        Assert.AreEqual(0UL, batched.Clock);
        Assert.AreEqual(0, batched.Bus.InterruptLevel);

        Random random = new(1573);
        while (eager.Clock < 450_000)
        {
            if (eager.Bus.Accelerator is not null && random.Next(8) == 0)
            {
                // Toggle between 8 MHz and cached 16 MHz so odd single-board-clock steps are exercised too.
                byte speed = (byte)(random.Next(2) * 3);
                eager.Bus.WriteByte(0xFF_8E21, speed);
                batched.Bus.WriteByte(0xFF_8E21, speed);
            }

            ulong cycles = random.Next(8) == 0 ? (ulong)random.Next(0, 9) : (ulong)random.Next(1, 4500);
            if (random.Next(3) == 0)
            {
                ulong target = eager.Clock + cycles;
                while (eager.Clock < target) { eager.Step(); }
                while (eager.RunDevices()) { }
                eager.Bus.RunTo(eager.Clock);
                batched.RunTo(target);
            }
            else
            {
                ulong end = eager.Clock + cycles;
                while (eager.Clock < end) { eager.Step(); }
                batched.Run(cycles);
                if (eager.Clock > 0 && random.Next(8) == 0)
                {
                    ulong past = eager.Clock - 1;
                    while (eager.RunDevices()) { }
                    eager.Bus.RunTo(eager.Clock);
                    batched.RunTo(past);
                }
            }

            Assert.AreEqual(eager.Clock, batched.Clock);
            Assert.AreEqual(eager.Bus.DeviceClock, batched.Bus.DeviceClock);
            Assert.AreEqual(eager.LastCycle, batched.LastCycle);
            Assert.AreEqual(eager.Processor.InterruptLevel, batched.Processor.InterruptLevel);
            Assert.AreEqual(eager.Bus.InterruptLevel, batched.Bus.InterruptLevel);
            Assert.AreEqual(eager.Bus.InterruptClock, batched.Bus.InterruptClock);
            Assert.AreEqual(eager.Bus.MemoryController.VideoAddress, batched.Bus.MemoryController.VideoAddress);
        }

        eager.Bus.Audio.Flush();
        batched.Bus.Audio.Flush();
        Assert.AreEqual(eagerAudio.Hash, batchedAudio.Hash);
        Assert.AreEqual(StBusTests.FrameHash(eager.Bus), StBusTests.FrameHash(batched.Bus));
    }

    /// <summary>
    ///  <see cref="StMachine.RunTo"/> slices a final long division step in <c>DeviceClocks</c> pieces and handles a
    ///  halted 68000 identically to eager stepping.
    /// </summary>
    [TestMethod]
    public void LongStepAndHaltedBatchesMatchSteps()
    {
        StMachine eager = CreateDivisionProgram();
        StMachine batched = CreateDivisionProgram();
        for (int step = 0; step < 40; step++)
        {
            ulong target = eager.Clock + (ulong)(13 + (step * 7));
            while (eager.Clock < target) { eager.Step(); }
            while (eager.RunDevices()) { }
            eager.Bus.RunTo(eager.Clock);
            batched.RunTo(target);
            Assert.AreEqual(eager.Clock, batched.Clock);
            Assert.AreEqual(eager.Bus.DeviceClock, batched.Bus.DeviceClock);
            Assert.AreEqual(eager.Processor.Registers, batched.Processor.Registers);
            Assert.AreEqual(eager.Bus.KeyboardAcia.Status, batched.Bus.KeyboardAcia.Status);
        }

        // Odd reset stack and program vectors halt the 68000 on a double fault; batches still advance the board.
        byte[] badRom = new byte[StModel.RomSize];
        BinaryPrimitives.WriteUInt32BigEndian(badRom, 1);
        BinaryPrimitives.WriteUInt32BigEndian(badRom.AsSpan(4), 1);
        StMachine haltedEager = new(StModel.St, badRom, new byte[StKeyboard.RomSize]);
        StMachine haltedBatched = new(StModel.St, badRom, new byte[StKeyboard.RomSize]);
        while (haltedEager.Clock < 20_000)
        {
            ulong end = haltedEager.Clock + 333;
            while (haltedEager.Clock < end) { haltedEager.Step(); }
            haltedBatched.Run(333);
            Assert.IsTrue(haltedBatched.Processor.IsHalted);
            Assert.AreEqual(haltedEager.Clock, haltedBatched.Clock);
            Assert.AreEqual(haltedEager.Bus.DeviceClock, haltedBatched.Bus.DeviceClock);
            Assert.AreEqual(haltedEager.Bus.InterruptLevel, haltedBatched.Bus.InterruptLevel);
        }

        static StMachine CreateDivisionProgram()
        {
            byte[] rom = new byte[StModel.RomSize];
            BinaryPrimitives.WriteUInt32BigEndian(rom, 0x8000);
            BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), 0xFC_0010);
            ReadOnlySpan<byte> code =
            [
                0x74, 0x7F,             // MOVEQ #127,D2
                0x84, 0xFC, 0x00, 0x03, // DIVU.W #3,D2 (~140 clocks)
                0x60, 0xF8              // BRA.S to the start
            ];

            code.CopyTo(rom.AsSpan(0x10));
            byte[] keyboard = new byte[StKeyboard.RomSize];
            ReadOnlySpan<byte> sends = [0x86, 5, 0x97, 0x10, 0x86, 2, 0x97, 0x11, 0xD6, 0x11, 0xC5, 0x20, 0x27, 0xFA, 0x97, 0x13, 0x4C, 0x20, 0xF5];
            sends.CopyTo(keyboard);
            keyboard[^2] = 0xF0;
            return new(StModel.St, rom, keyboard);
        }
    }

    private static StMachine RasterProgram(string id)
    {
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        byte[] rom = new byte[model.TosSize];
        BinaryPrimitives.WriteUInt32BigEndian(rom, 0x8000);
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), model.TosAddress + 0x10);
        ReadOnlySpan<byte> program =
        [
            0x52, 0x40,                         // ADDQ.W #1,D0
            0x33, 0xC0, 0x00, 0xFF, 0x82, 0x40, // MOVE.W D0,[$FF8240]
            0x33, 0xC0, 0x00, 0x00, 0x10, 0x00, // MOVE.W D0,[$1000]
            0x12, 0x39, 0x00, 0xFF, 0xFA, 0x21, // MOVE.B [$FFFA21],D1
            0x60, 0xEA                          // BRA to the start
        ];

        program.CopyTo(rom.AsSpan(0x10));
        StMachine machine = new(model, rom, new byte[StKeyboard.RomSize]);
        StBus bus = machine.Bus;
        bus.WriteByte(0xFF_8001, model.RamSize == 0x20_0000 ? 0xA : 5);
        bus.WriteByte(0xFF_8203, 0x10);
        bus.WriteByte(0xFF_820A, 2);
        bus.WriteByte(0xFF_FA21, 17);
        bus.WriteByte(0xFF_FA1B, 8);
        if (model.IsEnhanced)
        {
            bus.WriteByte(0xFF_820F, 2);
            bus.WriteByte(0xFF_8265, 3);
        }

        if (model == StModel.MegaSt)
        {
            bus.WriteWord(0xFF_8A28, 0xFFFF);
            bus.WriteWord(0xFF_8A2A, 0xFFFF);
            bus.WriteWord(0xFF_8A2C, 0xFFFF);
            bus.WriteWord(0xFF_8A2E, 2);
            bus.WriteWord(0xFF_8A34, 0x1000);
            bus.WriteWord(0xFF_8A36, 1024);
            bus.WriteWord(0xFF_8A38, 1);
            bus.WriteByte(0xFF_8A3B, 15);
            bus.WriteByte(0xFF_8A3C, 0x80);
        }

        bus.WriteByte(0xFF_8800, 0);
        bus.WriteByte(0xFF_8802, 19);
        bus.WriteByte(0xFF_8800, 7);
        bus.WriteByte(0xFF_8802, 0x3E);
        bus.WriteByte(0xFF_8800, 8);
        bus.WriteByte(0xFF_8802, 12);
        return machine;
    }

    /// <summary>
    ///  TOS 1.04's no-disk boot: trace checkpoints, PCM and the scanned desktop from the eager board.
    /// </summary>
    [TestMethod]
    public void NoDiskBootTrace()
    {
        const string frame = "F4DDD84AB3B054A2A77A4A3EBC36C752DE9FBEAACEFB98EFE2D96E3931F45EF8";
        StMachine machine = new(
            StModel.St, StSdkModules.BuildTos(directory: null, "1.04"), StSdkModules.BuildKeyboard(directory: null));

        StBus bus = machine.Bus;
        HashingAudioSink audio = new();
        bus.Audio.Sink = audio;
        ulong hash = HashingAudioSink.Offset;
        for (ulong clock = 80_107; clock < 3 * StMachine.ClocksPerSecond; clock += 80_107)
        {
            machine.RunTo(clock);
            Mix(machine.Clock);
            Mix(machine.Processor.Registers.ProgramCounter);
            Mix(bus.Mfp.Inputs);
            Mix((uint)bus.InterruptLevel);
            Mix(bus.KeyboardAcia.Status);
            Mix(bus.MidiAcia.Status);
            Mix(bus.Dma.Status);
            Mix(bus.BusHeldUntil);
            Mix(bus.Glue.Frames);
        }

        bus.Audio.Flush();
        // The PSG waits move the boot's CPU checkpoints, but leave the PCM and desktop unchanged.
        Assert.AreEqual($"2E7D46E54FF307C1/FC73097130D550ED/{frame}", $"{hash:X16}/{audio.Hash:X16}/{StBusTests.FrameHash(bus)}");

        void Mix(ulong value) => hash = (hash ^ value) * 0x0000_0100_0000_01B3;
    }

    /// <summary>
    ///  A step's bus cycle names the bytes it moved, the clock counts the 68000's clocks, and a reset returns to the
    ///  ROM's entry with nothing pressed.
    /// </summary>
    [TestMethod]
    public void MachineRunsAndResets()
    {
        StMachine machine = Create();
        IMachine generic = machine;
        generic.Id.Should().Be("atarist");
        generic.Devices.Select(device => device.Id).Should().Equal("disk0", "disk1", "acsi0", "cartridge", "printer", "serial", "midi");
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();
        ulong start = machine.Clock;
        machine.Run(1000);
        ((IMachineClock)machine).Ticks.Should().Be(machine.Clock);
        machine.Clock.Should().BeInRange(start + 1000, start + 1020);

        machine.Bus.WriteByte(0x1001, 0x34);
        ProcessorCycle odd = generic.LastCycle;
        (odd.Address, odd.Value, odd.IsWord, odd.Operation).Should().Be(
            (0x1001u, (ushort)0x34, false, BusOperation.Write));

        generic.QueueKey((byte)'a');
        ((IKeyboard)machine).Pending.Should().Be(1);
        machine.Bus.Keyboard.SetKey(StKey.Return, down: true);
        ((IMachineLifecycle)machine).Reset(ResetKind.Warm);
        ((IKeyboard)machine).Pending.Should().Be(0);
        machine.Bus.Keyboard.IsDown(StKey.Return).Should().BeFalse();
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();
        machine.Clock.Should().BeGreaterThan(start + 1000, "the clock goes on");
    }

    /// <summary>
    ///  The machine's memory for a debugger: its areas' kinds, and writes to memory alone.
    /// </summary>
    [TestMethod]
    public void MemoryIsInspected()
    {
        IMemoryInspection memory = Create();
        memory.KindAt(0x1000).Should().Be(MemoryKind.Ram);
        memory.KindAt(0xFC_0000).Should().Be(MemoryKind.Rom);
        memory.KindAt(0xFF_8240).Should().Be(MemoryKind.Io);
        memory.KindAt(0x40_0000).Should().Be(MemoryKind.None);
        memory.CanPoke(0x1000).Should().BeTrue();
        memory.CanPoke(4).Should().BeFalse();
        memory.Poke(0x1000, 0x12);
        ((IMachine)memory).Peek(0x1000).Should().Be(0x12);
        Action poke = () => memory.Poke(0xFC_0000, 1);
        poke.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The <c>RESET</c> instruction resets the chips and not memory, and a horizontal blanking interrupt ends a
    ///  <c>STOP</c> through its autovector.
    /// </summary>
    [TestMethod]
    public void InstructionsReachTheBoard()
    {
        // RESET, then STOP #$2100; the interrupt's handler is an endless loop.
        byte[] rom = new byte[StModel.RomSize];
        byte[] vectors = [0x00, 0x00, 0x80, 0x00, 0x00, 0xFC, 0x00, 0x10];
        byte[] start = [0x4E, 0x70, 0x4E, 0x72, 0x21, 0x00];
        vectors.CopyTo(rom, 0);
        start.CopyTo(rom, 0x10);
        rom[0x40] = 0x60;
        rom[0x41] = 0xFE;
        StMachine machine = new(StModel.St, rom, new byte[StKeyboard.RomSize]);
        StBus bus = machine.Bus;
        bus.WriteByte(0xFF_8001, 0x05);
        bus.WriteWord(0x68, 0x00FC);
        bus.WriteWord(0x6A, 0x0040);
        bus.WriteByte(0xFF_8260, 1);
        bus.WriteByte(0xFF_820A, 2);
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        machine.StepInstruction();
        bus.Shifter.Resolution.Should().Be(0);
        bus.Glue.SyncMode.Should().Be(0);
        bus.ReadWord(0x6A).Should().Be(0x40);
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        machine.Run(1200);

        // Within the branch the counter can be a word before its target.
        machine.Processor.Registers.ProgramCounter.Should().BeInRange(0xFC_003E, 0xFC_0044);
    }

    /// <summary>
    ///  Batches preserve STOP's interrupt and trace boundaries and the clocks of the handler's bus cycles.
    /// </summary>
    /// <param name="stoppedStatus">The status set by STOP.</param>
    /// <param name="initialStatus">The status before STOP.</param>
    /// <param name="handler">The expected handler's marker.</param>
    [TestMethod]
    [DataRow(0x2100, 0x2000, 2)] // HBL wakes STOP.
    [DataRow(0x2200, 0x2000, 4)] // HBL is masked; VBL wakes STOP.
    [DataRow(0x2700, 0xA700, 9)] // A pending trace takes precedence even with interrupts masked.
    public void StoppedBatchesMatchSteps(int stoppedStatus, int initialStatus, int handler)
    {
        StMachine eager = CreateStoppedProgram();
        StMachine batched = CreateStoppedProgram();
        Random random = new(308);
        while (eager.Processor.Registers.D0 == 0 && eager.Clock < 200_000)
        {
            int count = random.Next(1, 200);
            for (int step = 0; step < count; step++) { eager.Step(); }
            batched.RunSteps(count);
            Assert.AreEqual(eager.Clock, batched.Clock);
            Assert.AreEqual(eager.Processor.Registers, batched.Processor.Registers);
            Assert.AreEqual(eager.Processor.IsStopped, batched.Processor.IsStopped);
            Assert.AreEqual(eager.Processor.InterruptLevel, batched.Processor.InterruptLevel);
            Assert.AreEqual(eager.Bus.InterruptClock, batched.Bus.InterruptClock);
            Assert.AreEqual(eager.LastCycle, batched.LastCycle);
        }

        Assert.AreEqual((uint)handler, eager.Processor.Registers.D0);

        StMachine eagerClocks = CreateStoppedProgram();
        StMachine batchedClocks = CreateStoppedProgram();
        while (eagerClocks.Processor.Registers.D0 == 0 && eagerClocks.Clock < 200_000)
        {
            ulong cycles = (ulong)random.Next(0, 800);
            ulong end = eagerClocks.Clock + cycles;
            while (eagerClocks.Clock < end) { eagerClocks.Step(); }
            if (random.Next(3) == 0)
            {
                while (eagerClocks.RunDevices()) { }
                eagerClocks.Bus.RunTo(eagerClocks.Clock);
                batchedClocks.RunTo(end);
            }
            else
            {
                batchedClocks.Run(cycles);
            }

            Assert.AreEqual(eagerClocks.Clock, batchedClocks.Clock);
            Assert.AreEqual(eagerClocks.Bus.DeviceClock, batchedClocks.Bus.DeviceClock);
            Assert.AreEqual(eagerClocks.Processor.Registers, batchedClocks.Processor.Registers);
            Assert.AreEqual(eagerClocks.Processor.IsStopped, batchedClocks.Processor.IsStopped);
            Assert.AreEqual(eagerClocks.Processor.InterruptLevel, batchedClocks.Processor.InterruptLevel);
            Assert.AreEqual(eagerClocks.Bus.InterruptClock, batchedClocks.Bus.InterruptClock);
            Assert.AreEqual(eagerClocks.LastCycle, batchedClocks.LastCycle);
        }

        Assert.AreEqual((uint)handler, batchedClocks.Processor.Registers.D0);

        StMachine CreateStoppedProgram()
        {
            byte[] rom = new byte[StModel.RomSize];
            byte[] stop = [0x4E, 0x72, (byte)(stoppedStatus >> 8), (byte)stoppedStatus, 0x60, 0xFE];
            stop.CopyTo(rom, 0x10);
            foreach (byte vector in new byte[] { 2, 4, 9 })
            {
                byte[] code = [0x70, vector, 0x12, 0x39, 0x00, 0xFF, 0xFC, 0x00, 0x60, 0xF8];
                code.CopyTo(rom, vector * 0x10);
            }

            if (handler == 2)
            {
                // The first VBL may wake STOP before the next HBL. Return and enter STOP again.
                rom[0x40] = 0x4E;
                rom[0x41] = 0x73;
                rom[0x15] = 0xFA;
            }

            StMachine machine = new(StModel.St, rom, new byte[StKeyboard.RomSize]);
            machine.Bus.WriteByte(0xFF_8001, 5);
            machine.Bus.WriteByte(0xFF_820A, 2);
            machine.Bus.RunTo(0);
            M68000BusAccess acknowledge = M68000BusAccess.ForByte(M68000FunctionCode.CpuSpace, 1);
            machine.Bus.Read(0xFF_FFF8, acknowledge, out _);
            machine.Bus.Read(0xFF_FFF4, acknowledge, out _);
            machine.Bus.WriteWord(0x24, 0x00FC);
            machine.Bus.WriteWord(0x26, 0x0090);
            machine.Bus.WriteWord(0x68, 0x00FC);
            machine.Bus.WriteWord(0x6A, 0x0020);
            machine.Bus.WriteWord(0x70, 0x00FC);
            machine.Bus.WriteWord(0x72, 0x0040);
            machine.Processor.Registers = new()
            {
                SupervisorStackPointer = 0x8000,
                StatusRegister = (ushort)initialStatus,
                ProgramCounter = 0xFC_0010
            };

            return machine;
        }
    }

    /// <summary>
    ///  Each TOS runs from reset to the desktop, whose screen in memory is byte for byte the one that
    ///  MAME 0.289's <c>st</c> has with the same ROM and disk.
    /// </summary>
    /// <param name="tos">The ROM.</param>
    /// <param name="hash">The SHA-256 of MAME's screen, 32,000 bytes at <c>$F8000</c>, at frame 1,080.</param>
    [TestMethod]
    [DataRow("tos100.bin", "9d277fc39d451723e3223c40aae2a3743d252446073fea6f2c7372bf61b7e480")]
    [DataRow("tos102.bin", "9d277fc39d451723e3223c40aae2a3743d252446073fea6f2c7372bf61b7e480")]
    [DataRow("tos104.bin", "70ee15ffe76d43c48ad6545e8cf64aa864b58dff11392bf198069f10a186740b")]
    public void TosReachesTheDesktop(string tos, string hash)
    {
        StMachine machine = StartTos(tos, StMonitor.Color);
        machine.Bus.MemoryController.VideoBase.Should().Be(Screen);
        machine.Bus.MemoryController.Configuration.Should().Be(0x05, "TOS found two banks of 512 KB");
        Convert.ToHexStringLower(SHA256.HashData(machine.Bus.MemoryController.Ram.Slice((int)Screen, ScreenSize)))
            .Should().Be(hash);

        machine.Bus.Ports.Printer.Held.ToArray().Should().BeEmpty();
        machine.Bus.Ports.Serial.Held.ToArray().Should().BeEmpty();
    }

    /// <summary>
    ///  A Mega ST reaches the same desktop.
    /// </summary>
    /// <param name="tos">The ROM.</param>
    /// <param name="hash">The SHA-256 of the screen, as MAME 0.289's <c>st</c> has it.</param>
    [TestMethod]
    [DataRow("tos102.bin", "9d277fc39d451723e3223c40aae2a3743d252446073fea6f2c7372bf61b7e480")]
    [DataRow("tos104.bin", "70ee15ffe76d43c48ad6545e8cf64aa864b58dff11392bf198069f10a186740b")]
    public void MegaStReachesTheDesktop(string tos, string hash)
    {
        const int megaScreen = 0x1F_8000;
        StMachine machine = StRoms.LoadMachineOrSkip(tos, StMonitor.Color, model: StModel.MegaSt);
        InsertDisk(machine);
        machine.RunTo(7 * StMachine.ClocksPerSecond);
        machine.Bus.MemoryController.VideoBase.Should().Be(megaScreen);
        Convert.ToHexStringLower(SHA256.HashData(machine.Bus.MemoryController.Ram.Slice(megaScreen, ScreenSize)))
            .Should().Be(hash);
    }

    /// <summary>
    ///  A STacy reaches the desktop on its panel, as an ST does on a monochrome monitor.
    /// </summary>
    [TestMethod]
    public void StacyReachesTheDesktop()
    {
        string stacy = Desktop(StModel.Stacy);
        stacy.Should().Be(Desktop(StModel.St));

        static string Desktop(StModel model)
        {
            StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Monochrome, model: model);
            InsertDisk(machine);
            machine.RunTo(7 * StMachine.ClocksPerSecond);
            machine.Bus.Shifter.Resolution.Should().Be(2);
            byte[] pixels = new byte[machine.Bus.Shifter.Width * machine.Bus.Shifter.Height * 4];
            machine.Bus.Shifter.Render(pixels, scanned: true);
            pixels.Distinct().Should().HaveCount(2);
            return Convert.ToHexStringLower(SHA256.HashData(pixels));
        }
    }

    /// <summary>
    ///  An STE's TOS waits ten seconds for a hard disk and reaches the same desktop, with its volumes set, and finds
    ///  the monitor and the size of memory.
    /// </summary>
    /// <param name="tos">The ROM.</param>
    /// <param name="kilobytes">The size of memory.</param>
    /// <param name="configuration">The configuration TOS gives it.</param>
    [TestMethod]
    [DataRow("tos106.bin", 1024, 0x05)]
    [DataRow("tos162.bin", 1024, 0x05)]
    [DataRow("tos162.bin", 512, 0x04)]
    [DataRow("tos106.bin", 4096, 0x0A)]
    public void SteReachesTheDesktop(string tos, int kilobytes, int configuration)
    {
        StMachine machine = StRoms.LoadMachineOrSkip(tos, StMonitor.Color, kilobytes * 1024, StModel.Ste);
        InsertDisk(machine);
        machine.RunTo(17 * StMachine.ClocksPerSecond);
        StMemoryController memory = machine.Bus.MemoryController;
        int screen = (kilobytes * 1024) - 0x8000;
        memory.VideoBase.Should().Be((uint)screen);
        memory.Configuration.Should().Be((byte)configuration);
        Convert.ToHexStringLower(SHA256.HashData(memory.Ram.Slice(screen, ScreenSize)))
            .Should().Be("70ee15ffe76d43c48ad6545e8cf64aa864b58dff11392bf198069f10a186740b", "it is TOS 1.04's");

        machine.Bus.Microwire?.Volume.MasterVolume.Should().Be(0);
        machine.Bus.Microwire?.Volume.Mix.Should().Be(1);
    }

    /// <summary>
    ///  TOS draws a window with the blitter as it does without it, once its Options menu turns that off.
    /// </summary>
    /// <param name="tos">The ROM.</param>
    [TestMethod]
    [DataRow(data: "tos102.bin")]
    [DataRow(data: "tos104.bin")]
    public void TosDrawsWithTheBlitter(string tos)
    {
        byte[] with = Draw(clicks: 0, out bool usedWith);
        byte[] without = Draw(clicks: 1, out bool usedWithout);
        usedWith.Should().BeTrue();
        usedWithout.Should().BeFalse();
        with.AsSpan().SequenceEqual(without).Should().BeTrue();

        byte[] Draw(int clicks, out bool used)
        {
            StMachine machine = StRoms.LoadMachineOrSkip(tos, StMonitor.Color, model: StModel.MegaSt);
            InsertDisk(machine);
            machine.RunTo(7 * StMachine.ClocksPerSecond);

            StKeyboard keyboard = machine.Bus.Keyboard;
            uint cursor = tos == "tos102.bin" ? 0x2740u : 0x2882u;
            MoveTo(182, 7);
            MoveTo(182, 69);
            for (int i = 0; i < clicks; i++) { Click(); }

            // A click elsewhere lets the menu go. Then a double click on drive A's icon.
            MoveTo(182, 129);
            Click();
            machine.Run(StMachine.ClocksPerSecond / 2);
            machine.Bus.WriteWord(0xFF_8A32, 0);
            MoveTo(37, 19);
            Click();
            Click();
            machine.Run(StMachine.ClocksPerSecond * 4);

            // The pointer is the same in the corner, whatever steps TOS has missed.
            keyboard.MoveMouse(400, 300);
            machine.Run(StMachine.ClocksPerSecond * 2);
            used = machine.Bus.ReadWord(0xFF_8A32) != 0;
            return machine.Bus.MemoryController.Ram.Slice(0x1F_8000, ScreenSize).ToArray();

            void MoveTo(int x, int y)
            {
                // TOS can miss relative steps. Read Line-A GCURX and GCURY before correcting the residual.
                for (int attempt = 0; attempt < 4; attempt++)
                {
                    if (Position() == (x, y)) { return; }
                    (int currentX, int currentY) = Position();
                    keyboard.MoveMouse(x - currentX, y - currentY);
                    machine.Run(StMachine.ClocksPerSecond / 2);
                }

                Position().Should().Be((x, y));
            }

            (int X, int Y) Position() => (machine.Bus.ReadWord(cursor), machine.Bus.ReadWord(cursor + 2));

            void Click()
            {
                keyboard.SetMouseButtons(left: true, right: false);
                machine.Run(StMachine.ClocksPerSecond / 20);
                keyboard.SetMouseButtons(left: false, right: false);
                machine.Run(StMachine.ClocksPerSecond / 10);
            }
        }
    }

    /// <summary>
    ///  TOS finds the monochrome monitor and other sizes of memory.
    /// </summary>
    /// <param name="ramSize">The size of memory.</param>
    /// <param name="configuration">The configuration TOS gives it.</param>
    [TestMethod]
    [DataRow(0x8_0000, 0x04)]
    [DataRow(0x40_0000, 0x0A)]
    public void TosSizesMemory(int ramSize, int configuration)
    {
        StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Monochrome, ramSize);
        machine.RunTo(StMachine.ClocksPerSecond * 3);
        machine.Bus.MemoryController.Configuration.Should().Be((byte)configuration);
        machine.Bus.MemoryController.VideoBase.Should().Be((uint)ramSize - 0x8000);
        machine.Bus.Shifter.Resolution.Should().Be(2);
    }

    /// <summary>
    ///  From TOS 1.04's desktop, the mouse opens drive A's window, and New Folder with a typed name writes a folder to
    ///  the disk, on a Mega ST with its clock's date.
    /// </summary>
    /// <param name="isMega">Whether the machine is a Mega ST.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DesktopMakesAFolder(bool isMega)
    {
        StModel model = isMega ? StModel.MegaSt : StModel.St;
        StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Color, model: model);
        InsertDisk(machine);
        machine.Bus.Clock?.SetTime(new(1989, 4, 6, 12, 34, 56), 1980);
        machine.RunTo((isMega ? 7UL : 6) * StMachine.ClocksPerSecond);
        StKeyboard keyboard = machine.Bus.Keyboard;

        // From the middle of the screen to drive A's icon, for a double click.
        keyboard.MoveMouse(-120, -80);
        Run(0.5);
        Click(0.05);
        Run(0.1);
        Click(0.05);
        Run(4);

        // The File menu drops as the pointer comes to it.
        keyboard.MoveMouse(47, -16);
        Run(0.5);
        keyboard.MoveMouse(5, 35);
        Run(0.5);
        Click(0.1);
        Run(1);
        foreach (char letter in "Stuff\r") { keyboard.Type(letter).Should().BeTrue(); }
        Run(4);

        // The root directory is sectors 7 to 13, the first of them the track's eighth.
        FloppyDisk disk = machine.Drives[0].Disk ?? throw new AssertFailedException("The disk is out.");
        ReadOnlySpan<byte> root = disk.Track(0, 0)[7].Data;
        root[32..43].SequenceEqual("STUFF      "u8).Should().BeTrue();
        root[43].Should().Be(0x10, "a folder's attribute");
        if (isMega)
        {
            // The date's day, month and years since 1980, and the time's hour.
            int date = root[56] | (root[57] << 8);
            (date & 31, (date >> 5) & 15, date >> 9, root[55] >> 3).Should().Be((6, 4, 9, 12));
        }

        disk.IsDirty.Should().BeTrue();

        // TOS writes the allocation tables a few seconds after the directory.
        Run(6);
        IMediaVolume volume = MediaRecognizer.Read(StDiskFormat.Encode(disk).Bytes, "st").Single().Volumes.Single();
        volume.List().Single(file => file.Path == "STUFF").IsDirectory.Should().BeTrue();
        volume.List("STUFF").Should().BeEmpty();
        volume.Problems.Should().BeEmpty();

        // The folder is on the disk as saved, in both formats.
        byte[] sectors = StDiskFormat.Encode(disk).Bytes;
        sectors.AsSpan((7 * 512) + 32, 11).SequenceEqual("STUFF      "u8).Should().BeTrue();
        StDiskFormat.Encode(MsaFormat.Read(MsaFormat.Encode(disk).Bytes)).Bytes.Should().Equal(sectors);

        void Run(double seconds) => machine.Run((ulong)(seconds * StMachine.ClocksPerSecond));

        void Click(double seconds)
        {
            keyboard.SetMouseButtons(left: true, right: false);
            Run(seconds);
            keyboard.SetMouseButtons(left: false, right: false);
        }
    }

    /// <summary>
    ///  TOS runs a program that a volume wrote to the disk's <c>AUTO</c> folder, which copies a file in another folder,
    ///  and the volume reads the copy.
    /// </summary>
    [TestMethod]
    public void TosReadsAndWritesAVolumesFiles()
    {
        byte[] contents = [.. Enumerable.Range(0, 5000).Select(index => (byte)(index * 11))];
        byte[] image = StBoard.FormattedImage();
        Change(volume => volume.MakeDirectory("AUTO"));
        Change(volume => volume.Write("AUTO/COPY.PRG", CopyProgram(@"\DATA\DEEP\IN.TXT", @"\DATA\OUT.TXT")));
        Change(volume => volume.MakeDirectory("DATA"));
        Change(volume => volume.MakeDirectory("DATA/DEEP"));
        Change(volume => volume.Write("DATA/DEEP/IN.TXT", contents));

        StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Color);
        machine.Drives[0].Insert(StDiskFormat.Read(image), "Test", "ST");
        // Give TOS time to flush both FAT copies after the AUTO program and floppy spin-up.
        machine.RunTo(12 * StMachine.ClocksPerSecond);
        FloppyDisk disk = machine.Drives[0].Disk ?? throw new AssertFailedException("The disk is out.");
        image = StDiskFormat.Encode(disk).Bytes;
        IDirectoryVolume volume = Open();
        volume.Problems.Should().BeEmpty();
        volume.List("DATA").Select(file => file.Path).Should().Equal("DATA/DEEP", "DATA/OUT.TXT");
        volume.Read("DATA/OUT.TXT").Should().Equal(contents);

        IDirectoryVolume Open() => (IDirectoryVolume)MediaRecognizer.Read(image, "st").Single().Volumes.Single();

        void Change(Func<IDirectoryVolume, byte[]> change) => image = change(Open());
    }

    /// <summary>
    ///  Atari's hard disk driver reads and writes a new hard disk's partitions, big ones too.
    /// </summary>
    /// <param name="megabytes">The disk's size.</param>
    /// <param name="drive">The last partition's drive.</param>
    [TestMethod]
    [DataRow(20, 'D')]
    [DataRow(100, 'F')]
    public void AtarisDriverUsesANewHardDisk(int megabytes, char drive)
    {
        NewImageKind kind = NewImage.Kinds.Single(kind => kind.Id == "atarist-hd");
        CopyToLastDrive(NewImage.Create(kind, ".img", kilobytes: megabytes * 1024), drive);
    }

    /// <summary>
    ///  Atari's hard disk driver reads and writes the last partition of a disk that was edited: one of an extended
    ///  partition's three, after one before it was deleted, or a big one that grew.
    /// </summary>
    [TestMethod]
    public void AtarisDriverUsesEditedPartitions()
    {
        const int Megabyte = 2048;
        byte[] image = PartitionedDisk.Create(new byte[60 * Megabyte * 512], PartitionScheme.Atari);
        foreach (int size in (int[])[5, 17, 5, 5, 5, 5, 5]) { image = Edit(disk => disk.Add(size * Megabyte)); }
        image = Edit(disk => disk.Delete(5));
        image = Edit(disk => disk.Resize(6, 9 * Megabyte));
        CopyToLastDrive(image, 'H');

        image = PartitionedDisk.Create(new byte[60 * Megabyte * 512], PartitionScheme.Atari);
        image = Edit(disk => disk.Add(4 * Megabyte));
        image = Edit(disk => disk.Add(17 * Megabyte));
        image = Edit(disk => disk.Resize(2, 31 * Megabyte));
        CopyToLastDrive(image, 'D');

        byte[] Edit(Func<PartitionedDisk, byte[]> change) => change(Partitions(image));
    }

    /// <summary>
    ///  A hard disk that starts with Atari's driver still does after its partitions were deleted, added, moved and
    ///  resized, the one with the driver among them.
    /// </summary>
    [TestMethod]
    public void AnEditedHardDiskStarts()
    {
        const int DriveBits = 0x4C2;
        byte[] image = StRoms.LoadHardDiskOrSkip();
        Partitions(image).Partitions.Select(partition => partition.Starts).Should().Equal(true, false, false, false);
        image = Partitions(image).Delete(2);
        image = Partitions(image).Resize(1, 6 * 2048);
        image = Partitions(image).Move(1, 5000);
        image = Partitions(image).Add(1000);
        image = Partitions(image).Add(1000);
        image = Partitions(image).Add(1000);
        PartitionedDisk disk = Partitions(image);
        disk.Partitions.Should().HaveCount(6);
        disk.Partitions.Single(partition => partition.Starts).Blocks.Should().Be(new BlockRun(5000, 6 * 2048));

        StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Color);
        machine.Bus.HardDisks[0].Insert(new(image, isReadOnly: false));
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "", "");
        machine.RunTo(9 * StMachine.ClocksPerSecond);
        machine.Bus.MemoryController.Ram[DriveBits + 3].Should().Be(0xFF, "drives C to H are there");
    }

    private static PartitionedDisk Partitions(byte[] image) =>
        MediaRecognizer.Read(image, "img").Single().Partitions ?? throw new InvalidOperationException("It has no partitions.");

    // Starts an ST with Atari's driver from a floppy, whose program copies a file from it to a hard disk's last drive.
    private static void CopyToLastDrive(byte[] hardDisk, char drive)
    {
        byte[] contents = [.. Enumerable.Range(0, 5000).Select(index => (byte)(index * 13))];
        byte[] floppy = StRoms.LoadDiskOrSkip("ahdi-4.02.st");
        floppy = First(floppy, "st").Write("IN.TXT", contents);
        floppy = First(floppy, "st").Write("AUTO/COPY.PRG", CopyProgram(@"A:\IN.TXT", $@"{drive}:\OUT.TXT"));
        MemoryBlockDevice disk = new(hardDisk, isReadOnly: false);

        StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Color);
        machine.Drives[0].Insert(StDiskFormat.Read(floppy), "Test", "ST");
        machine.Bus.HardDisks[0].Insert(disk);
        machine.RunTo(20 * StMachine.ClocksPerSecond);

        byte[] image = new byte[disk.BlockCount * 512];
        for (uint i = 0; i < disk.BlockCount; i++) { disk.ReadBlock(i, image.AsSpan((int)i * 512, 512)); }
        IMediaVolume last = MediaRecognizer.Read(image, "img").Single().Volumes[^1];
        last.Problems.Should().BeEmpty();
        last.Read("OUT.TXT").Should().Equal(contents);

        static IDirectoryVolume First(byte[] image, string extension) =>
            (IDirectoryVolume)MediaRecognizer.Read(image, extension).Single().Volumes[0];
    }

    // Fopen, Fread, Fcreate, Fwrite, Fclose and Pterm0, with the buffer in the BSS after the text.
    private static byte[] CopyProgram(string from, string to)
    {
        const int Buffer = 0x4000;
        AssemblyResult assembly = new NativeAssembler().Assemble(
            new AssemblySource($"""
                start:  CLR.W   -[A7]
                        PEA     [input,PC]
                        MOVE.W  #$3D,-[A7]
                        TRAP    #1
                        ADDQ.L  #8,A7
                        MOVE.W  D0,D6
                        PEA     [buffer,PC]
                        MOVE.L  #$4000,-[A7]
                        MOVE.W  D6,-[A7]
                        MOVE.W  #$3F,-[A7]
                        TRAP    #1
                        ADDA.W  #12,A7
                        MOVE.L  D0,D7
                        CLR.W   -[A7]
                        PEA     [output,PC]
                        MOVE.W  #$3C,-[A7]
                        TRAP    #1
                        ADDQ.L  #8,A7
                        MOVE.W  D0,D6
                        PEA     [buffer,PC]
                        MOVE.L  D7,-[A7]
                        MOVE.W  D6,-[A7]
                        MOVE.W  #$40,-[A7]
                        TRAP    #1
                        ADDA.W  #12,A7
                        MOVE.W  D6,-[A7]
                        MOVE.W  #$3E,-[A7]
                        TRAP    #1
                        ADDQ.L  #4,A7
                        CLR.W   -[A7]
                        TRAP    #1
                input:  .byte   "{from}", 0
                output: .byte   "{to}", 0
                buffer:
                """),
            new AssemblyOptions(M68000Isa.Name, 0, Buffer));

        assembly.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> text = assembly.Sections[0].Bytes.Span;
        byte[] program = new byte[StProgram.HeaderLength + text.Length + 4];
        BinaryPrimitives.WriteUInt16BigEndian(program, StProgram.Signature);
        BinaryPrimitives.WriteInt32BigEndian(program.AsSpan(2), text.Length);
        BinaryPrimitives.WriteInt32BigEndian(program.AsSpan(10), Buffer);
        text.CopyTo(program.AsSpan(StProgram.HeaderLength));
        return program;
    }

    /// <summary>
    ///  The first 520STs' boot ROM, with no TOS on the disk, asks for the system disk: its screen is up.
    /// </summary>
    [TestMethod]
    public void BootRomAsksForADisk()
    {
        StMachine machine = StRoms.LoadMachineOrSkip("tos099.bin", StMonitor.Color);
        InsertDisk(machine);
        machine.RunTo(4 * StMachine.ClocksPerSecond);
        machine.Bus.MemoryController.VideoBase.Should().Be(0x1_8000);
        machine.Bus.FloppyController.LastCommand.Should().NotBe(0);
        machine.Processor.IsHalted.Should().BeFalse();
    }

    private static StMachine StartTos(string tos, StMonitor monitor)
    {
        StMachine machine = StRoms.LoadMachineOrSkip(tos, monitor);
        InsertDisk(machine);
        machine.RunTo(6 * StMachine.ClocksPerSecond);
        return machine;
    }

    private static void InsertDisk(StMachine machine) =>
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "Test", "ST");

    // A machine whose ROM starts at $FC0010 with an endless loop.
    private static StMachine Create()
    {
        byte[] rom = new byte[StModel.RomSize];
        byte[] start = [0x00, 0x00, 0x80, 0x00, 0x00, 0xFC, 0x00, 0x10, 0, 0, 0, 0, 0, 0, 0, 0, 0x4E, 0x71, 0x60, 0xFC];
        start.CopyTo(rom, 0);
        return new(StModel.St, rom, new byte[StKeyboard.RomSize]);
    }

    /// <summary>
    ///  TOS jumps to a diagnostic cartridge's code almost at once, with the address to return to in A6.
    /// </summary>
    /// <param name="tos">The ROM.</param>
    [TestMethod]
    [DataRow("tos100.bin")]
    [DataRow("tos104.bin")]
    [DataRow("tos162.bin")]
    public void TosStartsADiagnosticCartridge(string tos)
    {
        StModel model = tos == "tos162.bin" ? StModel.Ste : StModel.St;
        StMachine machine = StRoms.LoadMachineOrSkip(tos, StMonitor.Color, model: model);

        // The number TOS looks for, and a branch to itself.
        machine.Bus.CartridgePort.Insert(new([0xFA, 0x52, 0x23, 0x5F, 0x60, 0xFE]), "test", "ROM");
        machine.Run(StMachine.ClocksPerSecond / 10);
        machine.StepInstruction();
        machine.Processor.Registers.ProgramCounter.Should().Be(0xFA_0004);
        machine.Bus.Area(machine.Processor.Registers.A6).Should().Be(StMemoryArea.Rom);
    }
}
