// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="PetSysProgram"/>'s program files, on PETs whose ROMs are built from the SDK's sources: the BASIC line
///  each BASIC stores for <c>SYS</c>, the file launched as a debug session loads it, and the file on a tape loaded
///  with <c>LOAD</c> and started with <c>RUN</c>.
/// </summary>
[TestClass]
public class PetSysProgramTests
{
    private const string Message = "SYS OK";

    private static string PetSources => Path.Join(BasicNames.Inputs, "Pet");

    /// <summary>
    ///  The code after the stub is at 1037, and the file is the line, the end of the program and the code.
    /// </summary>
    [TestMethod]
    public void CodeFollowsTheLine()
    {
        PetSysProgram.CodeAddress().Should().Be(0x040D);
        PetSysProgram.Build([0x60]).Should().Equal(
            0x01, 0x04,
            0x0B, 0x04, 0x0A, 0x00, 0x9E, (byte)'1', (byte)'0', (byte)'3', (byte)'7', 0x00,
            0x00, 0x00,
            0x60);
    }

    /// <summary>
    ///  Code at an address of its own is reached through zeros, and the line's digits are that address's.
    /// </summary>
    [TestMethod]
    public void CodeAtAnAddressIsPadded()
    {
        byte[] prg = PetSysProgram.Build([0xEA, 0x60], 0x1000, lineNumber: 63999);
        prg.Length.Should().Be(2 + 0x1002 - 0x0401);
        prg[4..12].Should().Equal(0xFF, 0xF9, 0x9E, (byte)'4', (byte)'0', (byte)'9', (byte)'6', 0x00);
        prg.AsSpan(14, 0x1000 - 0x040D).IndexOfAnyExcept((byte)0).Should().Be(-1);
        prg[^2..].Should().Equal(0xEA, 0x60);
        PetSysProgram.Stub(0x1000, 63999).Should().Equal(prg[..14]);
    }

    /// <summary>
    ///  Code that would overlap the line, or pass <c>$FFFF</c>, is refused, as are line numbers BASIC refuses.
    /// </summary>
    [TestMethod]
    public void OutOfRangeIsRefused()
    {
        FluentActions.Invoking(() => PetSysProgram.Build([0x60], 0x040C)).Should().ThrowExactly<ArgumentException>();
        FluentActions.Invoking(() => PetSysProgram.Build([0x60, 0x60], 0xFFFF)).Should().ThrowExactly<ArgumentException>();
        FluentActions.Invoking(() => PetSysProgram.Build([])).Should().ThrowExactly<ArgumentException>();
        FluentActions.Invoking(() => PetSysProgram.Build([0x60], lineNumber: 64000)).Should().Throw<ArgumentOutOfRangeException>();
        FluentActions.Invoking(() => PetSysProgram.Stub(0x10000)).Should().Throw<ArgumentOutOfRangeException>();
        PetSysProgram.Build([0x60], 0xFFFF).Length.Should().Be(2 + 0x10000 - 0x0401);
    }

    /// <summary>
    ///  Each BASIC stores the line typed in as the stub has it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="line">The line typed.</param>
    /// <param name="address">The address it calls.</param>
    /// <param name="lineNumber">Its number.</param>
    [TestMethod]
    [DataRow(PetModel.Pet2001, "10 SYS1037", 1037, 10)]
    [DataRow(PetModel.Pet2001Basic2, "10 SYS1037", 1037, 10)]
    [DataRow(PetModel.Pet4032, "10 SYS1037", 1037, 10)]
    [DataRow(PetModel.Pet4032, "63999 SYS65535", 65535, 63999)]
    [DataRow(PetModel.Pet2001Basic2, "0 SYS8", 8, 0)]
    public void EachBasicStoresTheLine(PetModel model, string line, int address, int lineNumber)
    {
        PetMachine machine = new(PetSdkModules.BuildRoms(model, PetSources), model);
        PetMachineTests.RunToReady(machine);
        PetMachineTests.Type(machine, line + "\r");

        byte[] stub = PetSysProgram.Stub(address, lineNumber);
        machine.Bus.Ram.Slice(0x0401, stub.Length - 2).ToArray().Should().Equal(stub[2..], Screen(machine));
    }

    /// <summary>
    ///  The file, launched as a debug session launches a <c>.prg</c>, runs its code.
    /// </summary>
    /// <param name="model">The model, by its launch name.</param>
    /// <param name="address">The code's address, or 0 for right after the line.</param>
    [TestMethod]
    [DataRow("pet2001-basic2", 0)]
    [DataRow("pet2001-basic2", 0x1000)]
    [DataRow("pet4032", 0)]
    [DataRow("pet4032", 0x1000)]
    [DataRow("pet2001", 0)]
    public void LaunchedFileRuns(string model, int address)
    {
        // Built here rather than by Launch, which takes RETROCORE_PET_ROMS's dumps when it is set.
        PetModel pet = model switch
        {
            "pet4032" => PetModel.Pet4032,
            "pet2001" => PetModel.Pet2001,
            _ => PetModel.Pet2001Basic2
        };

        PetMachine machine = new(PetSdkModules.BuildRoms(pet, PetSources), pet, pet == PetModel.Pet4032 ? 32 : 8);
        PetDebugTarget target = new(machine);
        target.SetBasicSymbols(PetSdkModules.AssembleBasic(PetSources, pet).SymbolsWithHistoricalNames);
        machine.Run(7);
        target.Boot(3);
        target.LoadPrg(Program(address), run: true, entry: null);
        PetTapeTests.WaitForReady(target.Machine);

        target.Machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == Message, Screen(target.Machine));
    }

    /// <summary>
    ///  The file on a TAP tape loads with <c>LOAD</c> and runs its code with <c>RUN</c>.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(PetModel.Pet2001Basic2)]
    [DataRow(PetModel.Pet4032)]
    [DataRow(PetModel.Pet2001)]
    public void TapeLoadsAndRuns(PetModel model)
    {
        byte[] image = PetSysProgram.ToTap("sysok", Program(0));
        CommodoreTape tape = TapFormat.Read(image);
        tape.Pulses.Should().Equal(PetSysProgram.ToTape("sysok", Program(0)).Pulses);

        PetMachine machine = new(PetSdkModules.BuildRoms(model, PetSources), model);
        PetMachineTests.RunToReady(machine);
        machine.Bus.Cassette1.Insert(tape, "sysok.tap", "TAP");
        machine.Bus.Cassette1.Play();
        PetMachineTests.Type(machine, "LOAD\r");
        PetTapeTests.WaitForReady(machine, MediaSpeed.Normal);
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND SYSOK", Screen(machine));

        PetMachineTests.Type(machine, "RUN\r");
        PetTapeTests.WaitForReady(machine);
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == Message, Screen(machine));
    }

    /// <summary>
    ///  The guarded transfer returns through the ROM and runs the same program while omitting its tape time.
    /// </summary>
    /// <param name="padding">The extra payload following the program.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(257)]
    public void ProjectTapeSkipMatchesRomLoad(int padding)
    {
        byte[] prg = Program(0);
        int size = prg.Length;
        Array.Resize(ref prg, size + padding);
        for (int index = size; index < prg.Length; index++) { prg[index] = (byte)(index * 3); }
        var (normal, normalCycles, normalPosition) = Load(skip: false);
        var (fast, fastCycles, fastPosition) = Load(skip: true);
        fastPosition.Should().Be(normalPosition);
        fastCycles.Should().BeLessThan(normalCycles);
        fast.Should().Equal(normal);

        (string[] Screen, ulong Cycles, int Position) Load(bool skip)
        {
            PetMachine machine = new(PetSdkModules.BuildRoms(PetModel.Pet4032, PetSources), PetModel.Pet4032, 32);
            PetDebugTarget target = new(machine);
            target.SetFastIo(enabled: true);
            machine.Run(7);
            CommodoreTape tape = PetSysProgram.ToTape("SYSOK", prg);
            machine.Bus.Cassette1.Insert(tape, "test", "TAP");
            machine.Bus.Cassette1.Play();
            PetTapeSkip? transfer = skip ? PetTapeSkip.Prepare(target, "SYSOK", prg) : null;
            while (!target.ShowsReady)
            {
                machine.Processor.CycleCount.Should().BeLessThan(3_000_000);
                machine.Run(4096);
            }

            foreach (char key in "LOAD\r") { target.Key(key).Should().BeTrue(); }
            bool completed = false;
            while (!machine.Processor.IsInstructionBoundary || machine.Processor.Registers.ProgramCounter != 0xF418)
            {
                if (transfer is not null && machine.Processor.Registers.ProgramCounter == PetTapeSkip.Boundary)
                {
                    completed |= transfer.TryComplete();
                }

                machine.StepCycle();
                if (machine.Processor.CycleCount >= 30_000_000) { Assert.Fail(Screen(machine)); }
            }

            completed.Should().Be(skip, "a fallback is not a Skip pass");
            int position = machine.Bus.Cassette1.Position;
            ulong cycles = machine.Processor.CycleCount;
            if (!skip) { cycles.Should().BeGreaterThanOrEqualTo((ulong)tape.Pulses.Take(position).Sum()); }
            machine.Bus.Cassette1.Motor.Should().BeFalse();
            machine.Bus.Cassette1.Read.Should().BeTrue();
            machine.Bus.Ram[0x96].Should().Be(0);
            machine.Bus.Ram.Slice(0x90, 2).ToArray().Should().Equal(0x55, 0xE4);
            machine.Bus.Ram.Slice(0xC7, 2).ToArray().Should().Equal(machine.Bus.Ram.Slice(0xC9, 2).ToArray());
            machine.Bus.Ram.Slice(0x401, prg.Length - 2).ToArray().Should().Equal(prg.AsSpan(2).ToArray());
            PetTapeTests.WaitForReady(machine);
            PetMachineTests.Type(machine, "RUN\r");
            PetTapeTests.WaitForReady(machine);
            machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == Message, Screen(machine));
            return (machine.ReadTextScreen(), cycles, position);
        }
    }

    /// <summary>
    ///  A TAP with changed pulse data cannot enter the shortcut even when it is marked saved.
    /// </summary>
    [TestMethod]
    public void DamagedProjectTapeFallsBackBeforeChangingState()
    {
        byte[] prg = Program(0);
        PetMachine machine = new(PetSdkModules.BuildRoms(PetModel.Pet4032, PetSources), PetModel.Pet4032, 32);
        PetDebugTarget target = new(machine);
        int[] pulses = PetSysProgram.ToTape("SYSOK", prg).Pulses.ToArray();
        pulses[^100]++;
        CommodoreTape damaged = new(pulses);
        machine.Bus.Cassette1.Insert(damaged, "test", "TAP");
        machine.Bus.Cassette1.Play();

        PetTapeSkip.Prepare(target, "SYSOK", prg).Should().BeNull();
        machine.Bus.Cassette1.Position.Should().Be(0);
        machine.Processor.CycleCount.Should().Be(0);
    }

    /// <summary>
    ///  The live, batched runner loads an independently framed tape like the ROM, and reports a real transfer.
    /// </summary>
    /// <param name="model">The PET ROM family.</param>
    /// <param name="command">The BASIC load command.</param>
    /// <param name="port">The cassette port.</param>
    [TestMethod]
    [DataRow(PetModel.Pet4032, "LOAD\r", 1)]
    [DataRow(PetModel.Pet4032, "LOAD\"SYSOK\",1\r", 1)]
    [DataRow(PetModel.Pet4032Business, "LOAD\r", 1)]
    [DataRow(PetModel.Pet4032Business, "LOAD\"SYSOK\",1\r", 1)]
    [DataRow(PetModel.Pet2001Basic2, "LOAD\r", 1)]
    [DataRow(PetModel.Pet2001Basic2, "LOAD\"SYSOK\",1\r", 1)]
    [DataRow(PetModel.Pet4032, "LOAD\"SYSOK\",2\r", 2)]
    [DataRow(PetModel.Pet4032, "LOAD\"\",2\r", 2)]
    [DataRow(PetModel.Pet4032Business, "LOAD\"SYSOK\",2\r", 2)]
    [DataRow(PetModel.Pet4032Business, "LOAD\"\",2\r", 2)]
    [DataRow(PetModel.Pet2001Basic2, "LOAD\"SYSOK\",2\r", 2)]
    public void LiveTapeSkipMatchesRomLoad(PetModel model, string command, int port)
    {
        byte[] prg = Program(0);
        var (normalScreen, normalCycles, normalPosition) = Load(MediaSpeed.Normal);
        var (skipScreen, skipCycles, skipPosition) = Load(MediaSpeed.Skip);
        skipScreen.Should().Equal(normalScreen);
        skipPosition.Should().Be(normalPosition);
        skipCycles.Should().BeLessThan(normalCycles);

        (string[] Screen, ulong Cycles, int Position) Load(MediaSpeed mode)
        {
            PetMachine machine = new(PetSdkModules.BuildRoms(model, PetSources), model, 32);
            PetDebugTarget target = new(machine);
            target.SetFastIo(enabled: true);
            machine.Run(7);
            while (!target.ShowsReady)
            {
                machine.Processor.CycleCount.Should().BeLessThan(3_000_000);
                machine.Run(4096);
            }

            CommodoreTape tape = KnownTape(prg);
            CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
            deck.Insert(tape, "known.tap", "TAP");
            deck.Play();
            foreach (char key in command) { target.Key(key).Should().BeTrue(); }
            ulong start = machine.Processor.CycleCount;
            bool Done()
            {
                if (deck.Position < tape.Pulses.Count - 78) { return false; }
                string[] screen = machine.ReadTextScreen();
                int last = Array.FindLastIndex(screen, line => line.Trim().Length != 0);
                return last >= 0 && screen[last].StartsWith("READY.", StringComparison.Ordinal);
            }

            int skips = mode == MediaSpeed.Normal
                ? MediaRun.Until(target, Done, 40_000_000, "PET LOAD", tape: MediaSpeed.Normal)
                : MediaRun.Until(target, Done, 40_000_000, "PET LOAD");

            skips.Should().Be(mode == MediaSpeed.Skip ? 1 : 0, "a fallback is not a Skip pass");
            machine.Bus.Ram.Slice(0x401, prg.Length - 2).ToArray().Should().Equal(prg.AsSpan(2).ToArray());
            deck.Motor.Should().BeFalse();
            return (machine.ReadTextScreen(), machine.Processor.CycleCount - start, deck.Position);
        }
    }

    /// <summary>
    ///  Either 4032's ROM stops cassette 2's motor just as the header's pulse <see cref="PetTapeSkip.HeaderEnd"/> ends,
    ///  so Skip starts from the next pulse's first cycle, and refuses a deck that has gone on into that pulse.
    /// </summary>
    /// <param name="model">The PET model.</param>
    [TestMethod]
    [DataRow(PetModel.Pet4032)]
    [DataRow(PetModel.Pet4032Business)]
    public void LiveTapeSkipTakesTheDeckAtTheHeadersPulseEnd(PetModel model)
    {
        byte[] prg = Program(0);
        (PetMachine machine, _) = LiveBoundary(prg, "LOAD\"\",2\r", model, port: 2);
        CommodoreDatasette deck = machine.Bus.Cassette2;
        deck.Position.Should().Be(PetTapeSkip.HeaderStop);
        deck.Read.Should().BeFalse();

        deck.Tick(motor: true, write: false);
        deck.Tick(motor: false, write: false);
        deck.Position.Should().Be(PetTapeSkip.HeaderStop);
        PetTapeSkip transfer = PetTapeSkip.Prepare(machine) ?? throw new AssertFailedException("Not prepared.");
        transfer.TryComplete().Should().BeFalse("the deck is in the middle of the pulse after the header's");
        deck.Position.Should().Be(PetTapeSkip.HeaderStop);
    }

    /// <summary>
    ///  A prepared transfer rechecks mutable devices, media and CPU state before changing the machine.
    /// </summary>
    /// <param name="model">The PET model.</param>
    /// <param name="port">The cassette port.</param>
    [TestMethod]
    [DataRow(PetModel.Pet4032, 1)]
    [DataRow(PetModel.Pet4032, 2)]
    [DataRow(PetModel.Pet4032Business, 1)]
    [DataRow(PetModel.Pet4032Business, 2)]
    public void LiveTapeSkipRechecksItsBoundary(PetModel model, int port)
    {
        byte[] prg = Program(0);
        (PetMachine machine, CommodoreTape tape) = LiveBoundary(prg, port == 1 ? "LOAD\r" : "LOAD\"SYSOK\",2\r", model, port);
        CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
        CommodoreDatasette other = port == 1 ? machine.Bus.Cassette2 : machine.Bus.Cassette1;
        PetTapeSkip transfer = PetTapeSkip.Prepare(machine) ?? throw new AssertFailedException("Tape was not prepared.");
        other.Insert(new CommodoreTape([352]), "other.tap", "TAP");
        Refused("another cassette was mounted");
        other.Eject();
        other.Tick(motor: true, write: false);
        Refused("the other cassette's motor is running");
        other.Tick(motor: false, write: false);

        if (port == 2)
        {
            // A falling edge, which the ROM's VIA flags, from either level the read line is parked at.
            bool level = machine.Bus.Via.CB1;
            machine.Bus.Via.CB1 = true;
            machine.Bus.Via.CB1 = false;
            (machine.Bus.Via.Peek(13) & 0x10).Should().Be(0x10);
            Refused("cassette 2's VIA read-line flag is pending");
            machine.Bus.Via.Write(13, 0x10);
            machine.Bus.Via.CB1 = level;
        }
        else
        {
            (machine.Bus.Pia1.ControlA & 0x80).Should().Be(0);
            machine.Bus.Pia1.CA1 = false;
            machine.Bus.Pia1.CA1 = true;
            (machine.Bus.Pia1.ControlA & 0x80).Should().Be(0x80);
            Refused("cassette 1's PIA read-line flag is pending");
            machine.Bus.Pia1.Read(0);
        }

        tape.MarkChanged();
        Refused("the tape became dirty without a version change");
        tape.MarkSaved();
        tape.IsWriteProtected = true;
        Refused("the media version changed");
        tape.IsWriteProtected = false;
        transfer = PetTapeSkip.Prepare(machine) ?? throw new AssertFailedException("Tape was not prepared again.");

        ProcessorSnapshot snapshot = machine.Processor.CaptureState();
        ProcessorExecutionState pending = snapshot.State;
        pending.PendingNmi = true;
        machine.Processor.RestoreState(new(snapshot.Variant, pending));
        Refused("an NMI edge was already latched");
        pending = snapshot.State;
        pending.IrqPolled = pending.IrqPending = true;
        machine.Processor.RestoreState(new(snapshot.Variant, pending));
        Refused("an IRQ was already sampled");
        machine.Processor.RestoreState(snapshot);

        byte expected = machine.Bus.Ram[0xD4];
        machine.Bus.Ram[0xD4] = (byte)(port == 1 ? 2 : 1);
        Refused("the ROM's selected device changed");
        machine.Bus.Ram[0xD4] = expected;

        if (machine.Keyboard.Business) { machine.Keyboard.Set(PetBusinessKey.Q, pressed: true); }
        else { machine.Keyboard.Set(PetKey.Q, pressed: true); }
        Refused("a physical key is held");
        if (machine.Keyboard.Business) { machine.Keyboard.Set(PetBusinessKey.Q, pressed: false); }
        else { machine.Keyboard.Set(PetKey.Q, pressed: false); }

        if (machine.Keyboard.Business) { machine.Keyboard.Set(PetBusinessKey.Stop, pressed: true); }
        else { machine.Keyboard.Set(PetKey.Stop, pressed: true); }
        Refused("STOP is held before the ROM has scanned it");
        if (machine.Keyboard.Business) { machine.Keyboard.Set(PetBusinessKey.Stop, pressed: false); }
        else { machine.Keyboard.Set(PetKey.Stop, pressed: false); }
        machine.Keyboard.Type(3).Should().BeTrue();
        Refused("STOP is queued for the keyboard");
        machine.Keyboard.Clear();

        machine.AddDisk(new Cbm4040Roms(new byte[0x3000], new byte[0x400], new byte[0x800]), 8);
        Refused("a disk was connected after preparation");
        machine.RemoveDisk(8).Should().BeTrue();

        deck.Eject();
        deck.Insert(tape, "known.tap", "TAP");
        deck.Play();
        Refused("the same tape was remounted");

        void Refused(string because)
        {
            byte[] ram = machine.Bus.Ram.ToArray();
            var registers = machine.Processor.Registers;
            int position = deck.Position;
            transfer.TryComplete().Should().BeFalse(because);
            machine.Bus.Ram.ToArray().Should().Equal(ram, because);
            machine.Processor.Registers.Should().Be(registers, because);
            deck.Position.Should().Be(position, because);
        }
    }

    /// <summary>
    ///  An untracked host can defer Skip while it has input left to deliver.
    /// </summary>
    /// <param name="allowSkip">Whether the host has finished delivering input.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void LiveTapeSkipWaitsForHostInput(bool allowSkip)
    {
        byte[] prg = Program(0);
        (PetMachine machine, _) = LiveBoundary(prg, "LOAD\r");
        CommodoreDatasette deck = machine.Bus.Cassette1;
        MediaSpeedPolicy speed = new(new PetDebugTarget(machine));
        speed.Apply((MediaSpeed.Skip, MediaSpeed.Fast));
        ulong before = machine.Processor.CycleCount;

        IDevice? skipped = speed.RunCycles(1, allowSkip);
        machine.Processor.CycleCount.Should().Be(before + 1);
        if (allowSkip)
        {
            skipped.Should().BeSameAs(deck);
            deck.Position.Should().BeGreaterThan(PetTapeSkip.HeaderEnd);
            machine.Bus.Ram.Slice(0x401, prg.Length - 2).ToArray().Should().Equal(prg.AsSpan(2).ToArray());
        }
        else
        {
            skipped.Should().BeNull();
            deck.Position.Should().Be(PetTapeSkip.HeaderEnd);
        }
    }

    /// <summary>
    ///  STOP held at the transfer boundary remains the ROM's decision instead of becoming a successful load.
    /// </summary>
    /// <param name="model">The PET ROM family.</param>
    /// <param name="port">The cassette port.</param>
    [TestMethod]
    [DataRow(PetModel.Pet4032, 1)]
    [DataRow(PetModel.Pet4032Business, 1)]
    [DataRow(PetModel.Pet2001Basic2, 1)]
    [DataRow(PetModel.Pet4032, 2)]
    [DataRow(PetModel.Pet4032Business, 2)]
    [DataRow(PetModel.Pet2001Basic2, 2)]
    public void LiveTapeSkipLetsTheRomHandleStop(PetModel model, int port)
    {
        byte[] prg = Program(0);
        var (normalScreen, normalRam, normalPosition) = Load(MediaSpeed.Normal);
        var (skipScreen, skipRam, skipPosition) = Load(MediaSpeed.Skip);
        skipScreen.Should().Equal(normalScreen);
        skipRam.Should().Equal(normalRam);
        skipPosition.Should().Be(normalPosition);
        string.Join('\n', skipScreen).Should().Contain("BREAK");

        (string[] Screen, byte[] Ram, int Position) Load(MediaSpeed speed)
        {
            (PetMachine machine, _) = LiveBoundary(prg, port == 1 ? "LOAD\r" : "LOAD\"SYSOK\",2\r", model, port);
            if (machine.Keyboard.Business) { machine.Keyboard.Set(PetBusinessKey.Stop, pressed: true); }
            else { machine.Keyboard.Set(PetKey.Stop, pressed: true); }
            PetDebugTarget target = new(machine);
            MediaRun.Until(target,
                () => machine.ReadTextScreen().Any(line => line.Contains("BREAK", StringComparison.Ordinal)),
                5_000_000, "PET LOAD interrupted by STOP", tape: speed).Should().Be(0);

            CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
            return (machine.ReadTextScreen(), machine.Bus.Ram.Slice(0x401, prg.Length - 2).ToArray(),
                deck.Position);
        }
    }

    /// <summary>
    ///  At the ROM's actual return, registers, stack, transfer state and deck match the real read.
    /// </summary>
    /// <param name="model">The PET ROM family.</param>
    /// <param name="command">The BASIC load command.</param>
    /// <param name="checksumBit">Changes the payload's checksum without running it.</param>
    /// <param name="port">The cassette port.</param>
    [TestMethod]
    [DataRow(PetModel.Pet4032, "LOAD\r", false, 1)]
    [DataRow(PetModel.Pet4032, "LOAD\"SYSOK\",1\r", true, 1)]
    [DataRow(PetModel.Pet4032Business, "LOAD\r", false, 1)]
    [DataRow(PetModel.Pet4032Business, "LOAD\"SYSOK\",1\r", true, 1)]
    [DataRow(PetModel.Pet2001Basic2, "LOAD\r", false, 1)]
    [DataRow(PetModel.Pet2001Basic2, "LOAD\"SYSOK\",1\r", true, 1)]
    [DataRow(PetModel.Pet4032, "LOAD\"SYSOK\",2\r", false, 2)]
    [DataRow(PetModel.Pet4032, "LOAD\"SYSOK\",2\r", true, 2)]
    [DataRow(PetModel.Pet4032Business, "LOAD\"SYSOK\",2\r", false, 2)]
    [DataRow(PetModel.Pet4032Business, "LOAD\"\",2\r", false, 2)]
    [DataRow(PetModel.Pet2001Basic2, "LOAD\"SYSOK\",2\r", true, 2)]
    public void LiveTapeSkipMatchesTheRomReturn(PetModel model, string command, bool checksumBit, int port)
    {
        byte[] prg = Program(0);
        if (checksumBit) { prg[^1] ^= 1; }
        var (normalRegisters, normalBytes, normalPosition) = Read(skip: false);
        var (skipRegisters, skipBytes, skipPosition) = Read(skip: true);
        skipRegisters.Should().Be(normalRegisters);
        skipBytes.Should().Equal(normalBytes);
        skipPosition.Should().Be(normalPosition);

        (ProcessorRegisters Registers, byte[] Bytes, int Position) Read(bool skip)
        {
            (PetMachine machine, CommodoreTape tape) = LiveBoundary(prg, command, model, port);
            CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
            machine.Bus.Ram[0x400] = 0x5A;
            machine.Bus.Ram[0x401 + prg.Length - 2] = 0xA5;
            if (skip)
            {
                MediaSpeedPolicy speed = new(new PetDebugTarget(machine));
                speed.Apply((MediaSpeed.Skip, MediaSpeed.Fast));
                speed.TrySkip(out var skipped).Should().BeTrue();
                skipped.Should().BeSameAs(deck);
            }
            else
            {
                while (deck.Position < tape.Pulses.Count - 80)
                {
                    machine.Run(256);
                    machine.Processor.CycleCount.Should().BeLessThan(40_000_000);
                }

                ushort tapeReturn = model == PetModel.Pet2001Basic2 ? (ushort)0xF8E5 : (ushort)0xF92A;
                while (!machine.Processor.IsInstructionBoundary || machine.Processor.Registers.ProgramCounter != tapeReturn)
                {
                    machine.StepCycle();
                    machine.Processor.CycleCount.Should().BeLessThan(40_000_000);
                }
            }

            machine.Bus.InterruptRequested.Should().BeFalse();
            machine.Processor.Signals.Should().Be(ProcessorSignals.None);
            deck.Motor.Should().BeFalse();
            deck.Read.Should().BeTrue();
            int stack = machine.Processor.Registers.StackPointer;
            int end = 0x401 + prg.Length - 2;
            byte[] ram = machine.Bus.Ram.ToArray();
            int header = port == 1 ? 0x27A : 0x33A;
            byte[] state =
            [
                .. ram[0x90..0x92], ram[0x96], ram[0x9D], ram[0xC3], .. ram[0xC7..0xCB],
                ram[0xD1], ram[0xD4], ram[0xD9], ram[0xDD], ram[0xDF], .. ram[0xFB..0xFD],
                .. ram[header..(header + 5)],
                .. ram[(0x101 + stack)..(0x103 + stack)], ram[0x400], .. ram[0x401..end], ram[end],
                machine.Bus.Pia1.ControlA, machine.Bus.Pia1.ControlB, machine.Bus.Via.Peek(14),
                (byte)(machine.Bus.Via.Peek(13) & 0x10)
            ];

            return (machine.Processor.Registers, state, deck.Position);
        }
    }

    /// <summary>
    ///  Damaged, truncated, dirty and other-model media cannot be prepared as a live transfer.
    /// </summary>
    /// <param name="port">The cassette port.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void LiveTapeSkipFallsBackForUnsupportedMedia(int port)
    {
        byte[] prg = Program(0);
        PetMachine machine = new(PetSdkModules.BuildRoms(PetModel.Pet4032, PetSources), PetModel.Pet4032, 32);
        machine.Bus.Ram[0xD4] = (byte)port;
        CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
        deck.Insert(KnownTape(prg), "known.tap", "TAP");
        PetTapeSkip.Prepare(machine).Should().NotBeNull("the clean tape is eligible before it is damaged");
        int[] pulses = KnownTape(prg).Pulses.ToArray();
        pulses[^100]++;
        deck.Insert(new CommodoreTape(pulses), "damaged.tap", "TAP");
        PetTapeSkip.Prepare(machine).Should().BeNull();
        deck.Insert(new CommodoreTape(pulses[..100]), "short.tap", "TAP");
        PetTapeSkip.Prepare(machine).Should().BeNull();
        deck.Insert(KnownTape(prg), "dirty.tap", "TAP", changed: true);
        PetTapeSkip.Prepare(machine).Should().BeNull();

        PetMachine other = new(PetSdkModules.BuildRoms(PetModel.Pet2001, PetSources), PetModel.Pet2001);
        other.Bus.Ram[0xD4] = (byte)port;
        (port == 1 ? other.Bus.Cassette1 : other.Bus.Cassette2).Insert(KnownTape(prg), "other.tap", "TAP");
        PetTapeSkip.Prepare(other).Should().BeNull();

        PetRoms roms = PetSdkModules.BuildRoms(PetModel.Pet2001Basic2, PetSources);
        byte[] altered = roms.Image.ToArray();
        altered[0xE100 - PetRoms.Base] ^= 1;
        PetMachine differentEditor = new(new PetRoms(altered, roms.Characters), PetModel.Pet2001Basic2, 32);
        differentEditor.Bus.Ram[0xD4] = (byte)port;
        (port == 1 ? differentEditor.Bus.Cassette1 : differentEditor.Bus.Cassette2).Insert(KnownTape(prg), "other.tap", "TAP");
        PetTapeSkip.Prepare(differentEditor).Should().BeNull("BASIC 2 also occupies the editor chip");

        roms = PetSdkModules.BuildRoms(PetModel.Pet4032Business, PetSources);
        altered = roms.Image.ToArray();
        altered[0xE100 - PetRoms.Base] ^= 1;
        differentEditor = new(new PetRoms(altered, roms.Characters), PetModel.Pet4032Business, 32);
        differentEditor.Bus.Ram[0xD4] = (byte)port;
        (port == 1 ? differentEditor.Bus.Cassette1 : differentEditor.Bus.Cassette2).Insert(KnownTape(prg), "other.tap", "TAP");
        PetTapeSkip.Prepare(differentEditor).Should().BeNull("the business keyboard has a different editor");
    }

    /// <summary>
    ///  A single-program T64 synthesizes the canonical tape, so it qualifies as that tape does.
    /// </summary>
    [TestMethod]
    public void SingleProgramT64QualifiesForLiveSkip()
    {
        byte[] image = T64Tests.TapeImage(0x04)[..0x62];
        image[0x22] = 1;
        image[0x24] = 1;
        image[0x48] = 0x60;
        PetMachine machine = new(PetSdkModules.BuildRoms(PetModel.Pet4032, PetSources), PetModel.Pet4032, 32);
        machine.Bus.Ram[0xD4] = 1;
        machine.Bus.Cassette1.Insert(T64Format.Read(image), "single.t64", "T64");
        PetTapeSkip.Prepare(machine).Should().NotBeNull();
    }

    /// <summary>
    ///  While the ROM reads a qualifying tape's header, Skip is pending rather than falling back; an unsupported tape
    ///  reports its fallback as soon as it plays.
    /// </summary>
    /// <param name="damaged">Whether the tape's data is damaged, so it cannot qualify.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void QualifyingHeaderIsNotReportedAsFallback(bool damaged)
    {
        byte[] prg = Program(0);
        PetMachine machine = new(PetSdkModules.BuildRoms(PetModel.Pet4032, PetSources), PetModel.Pet4032, 32);
        PetDebugTarget target = new(machine);
        target.SetFastIo(enabled: true);
        machine.Run(7);
        while (!target.ShowsReady) { machine.Run(4096); }
        int[] pulses = KnownTape(prg).Pulses.ToArray();
        if (damaged) { pulses[^100]++; }
        CommodoreDatasette deck = machine.Bus.Cassette1;
        deck.Insert(new CommodoreTape(pulses), "known.tap", "TAP");
        deck.Play();
        MediaSpeedPolicy speed = new(target);
        speed.Apply((MediaSpeed.Skip, MediaSpeed.Skip));
        foreach (char key in "LOAD\r") { target.Key(key).Should().BeTrue(); }
        while (deck.Position < 1000)
        {
            machine.Run(4096);
            machine.Processor.CycleCount.Should().BeLessThan(30_000_000);
        }

        speed.Active(tape: true).Should().BeSameAs(deck);
        speed.TapeSkipPending.Should().Be(!damaged);
        if (damaged) { speed.FallBack(tape: true).Should().BeSameAs(deck); }
        else
        {
            speed.FallBack(tape: true).Should().BeNull("the header is read before the data is skipped");
            machine.Bus.Cassette2.Insert(KnownTape(prg), "other.tap", "TAP");
            speed.TapeSkipPending.Should().BeFalse("a tape in the other Datasette refuses the transfer");
            speed.FallBack(tape: true).Should().BeSameAs(deck);
            machine.Bus.Cassette2.Eject();
            speed.TapeSkipPending.Should().BeTrue();
        }

        if (!damaged)
        {
            // A blocker present at the first look, then gone, must not stay cached as ineligible.
            MediaSpeedPolicy fresh = new(target);
            fresh.Apply((MediaSpeed.Skip, MediaSpeed.Skip));
            machine.Bus.Cassette2.Insert(KnownTape(prg), "other.tap", "TAP");
            fresh.TapeSkipPending.Should().BeFalse();
            machine.Bus.Cassette2.Eject();
            fresh.TapeSkipPending.Should().BeTrue("the other tape is gone");

            fresh.FallBack(tape: true, hostAllowsSkip: false).Should().BeSameAs(deck, "the host will not skip it");
            machine.Bus.Ram[0x9D] = 1;
            fresh.TapeSkipPending.Should().BeFalse("VERIFY is not skipped");
            machine.Bus.Ram[0x9D] = 0;
            machine.Bus.Ram[0xD4] = 2;
            fresh.TapeSkipPending.Should().BeFalse("LOAD reads the other cassette");
            fresh.FallBack(tape: true).Should().BeSameAs(deck);
            machine.Bus.Ram[0xD4] = 1;
            fresh.TapeSkipPending.Should().BeTrue();
        }

        speed.Set(tape: true, MediaSpeed.Fast);
        speed.TapeSkipPending.Should().BeFalse();
        speed.FallBack(tape: true).Should().BeNull("Fast was requested");
    }

    /// <summary>
    ///  Damaged copies follow the real ROM's repair and error paths even when Skip was requested.
    /// </summary>
    /// <param name="bothCopies">Whether both copies have a parity error.</param>
    /// <param name="port">The cassette port.</param>
    [TestMethod]
    [DataRow(false, 1)]
    [DataRow(true, 1)]
    [DataRow(false, 2)]
    [DataRow(true, 2)]
    public void DamagedLiveTapeFallsBackToTheRom(bool bothCopies, int port)
    {
        byte[] prg = Program(0);
        var (normalScreen, normalRam, normalPosition) = Load(MediaSpeed.Normal);
        var (skipScreen, skipRam, skipPosition) = Load(MediaSpeed.Skip);
        skipScreen.Should().Equal(normalScreen);
        skipRam.Should().Equal(normalRam);
        skipPosition.Should().Be(normalPosition);
        string screen = string.Join('\n', skipScreen);
        if (bothCopies) { screen.Should().Contain("LOAD ERROR"); }
        else
        {
            screen.Should().NotContain("LOAD ERROR");
            skipRam.AsSpan(0, prg.Length - 2).ToArray().Should().Equal(prg.AsSpan(2).ToArray());
        }

        (string[] Screen, byte[] Ram, int Position) Load(MediaSpeed mode)
        {
            PetMachine machine = new(PetSdkModules.BuildRoms(PetModel.Pet4032, PetSources), PetModel.Pet4032, 32);
            PetDebugTarget target = new(machine);
            machine.Run(7);
            while (!target.ShowsReady)
            {
                machine.Processor.CycleCount.Should().BeLessThan(3_000_000);
                machine.Run(4096);
            }

            int[] pulses = KnownTape(prg).Pulses.ToArray();
            int first = PetTapeSkip.HeaderEnd + 78 + 0x1500 + (9 * 20);
            int second = first + ((prg.Length - 2 + 1) * 20) + 81 + (9 * 20);
            DamageParity(first);
            if (bothCopies) { DamageParity(second); }
            CommodoreTape tape = new(pulses);
            CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
            deck.Insert(tape, "damaged.tap", "TAP");
            deck.Play();
            foreach (char key in port == 1 ? "LOAD\r" : "LOAD\"SYSOK\",2\r") { target.Key(key).Should().BeTrue(); }
            bool Done()
            {
                if (deck.Position < tape.Pulses.Count - 78) { return false; }
                string[] lines = machine.ReadTextScreen();
                int last = Array.FindLastIndex(lines, line => line.Trim().Length != 0);
                return last >= 0 && lines[last].StartsWith("READY.", StringComparison.Ordinal);
            }

            MediaRun.Until(target, Done, 40_000_000, "damaged PET LOAD", tape: mode).Should().Be(0);
            return (machine.ReadTextScreen(), machine.Bus.Ram.Slice(0x401, prg.Length - 2).ToArray(), deck.Position);

            void DamageParity(int start) => (pulses[start + 18], pulses[start + 19]) = (pulses[start + 19], pulses[start + 18]);
        }
    }

    private static (PetMachine Machine, CommodoreTape Tape) LiveBoundary(byte[] prg, string command, PetModel model = PetModel.Pet4032, int port = 1)
    {
        PetMachine machine = new(PetSdkModules.BuildRoms(model, PetSources), model, 32);
        PetDebugTarget target = new(machine);
        target.SetFastIo(enabled: true);
        machine.Run(7);
        while (!target.ShowsReady) { machine.Run(4096); }
        CommodoreTape tape = KnownTape(prg);
        CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
        deck.Insert(tape, "known.tap", "TAP");
        deck.Play();
        foreach (char key in command) { target.Key(key).Should().BeTrue(); }
        while (deck.Position < PetTapeSkip.HeaderEnd - 2)
        {
            machine.Run(256);
            machine.Processor.CycleCount.Should().BeLessThan(30_000_000);
        }

        while (!machine.Processor.IsInstructionBoundary || machine.Processor.Registers.ProgramCounter != PetTapeSkip.BoundaryFor(model))
        {
            machine.StepCycle();
            machine.Processor.CycleCount.Should().BeLessThan(30_000_000);
        }

        return (machine, tape);
    }

    // A standalone vector authored from the tape framing: it does not call the production tape builder.
    private static CommodoreTape KnownTape(byte[] prg)
    {
        int end = 0x0401 + prg.Length - 2;
        byte[] header = Enumerable.Repeat((byte)0x20, 192).ToArray();
        header[0] = 1;
        header[1] = 1;
        header[2] = 4;
        header[3] = (byte)end;
        header[4] = (byte)(end >> 8);
        "SYSOK"u8.CopyTo(header.AsSpan(5));
        List<int> pulses = [];
        Block(0x6A00, header);
        Block(0x1500, prg[2..]);
        return new(pulses);

        void Block(int leader, byte[] bytes)
        {
            pulses.AddRange(Enumerable.Repeat(352, leader));
            for (int copy = 0; copy < 2; copy++)
            {
                for (int sync = 9; sync > 0; sync--) { Byte((byte)(sync | (copy == 0 ? 0x80 : 0))); }
                byte checksum = 0;
                foreach (byte value in bytes)
                {
                    Byte(value);
                    checksum ^= value;
                }

                Byte(checksum);
                if (copy == 0)
                {
                    pulses.Add(672);
                    pulses.Add(352);
                }

                pulses.AddRange(Enumerable.Repeat(352, copy == 0 ? 79 : 80));
            }
        }

        void Byte(byte value)
        {
            pulses.Add(672);
            pulses.Add(504);
            bool parity = true;
            for (int bit = 0; bit < 8; bit++)
            {
                bool one = (value & (1 << bit)) != 0;
                Bit(one);
                parity ^= one;
            }

            Bit(parity);
        }

        void Bit(bool one)
        {
            pulses.Add(one ? 504 : 352);
            pulses.Add(one ? 352 : 504);
        }
    }

    // Code that prints the message through the kernal's CHROUT and returns to BASIC.
    private static byte[] Program(int address)
    {
        List<byte> code = [];
        foreach (char c in Message) { code.AddRange([0xA9, (byte)c, 0x20, 0xD2, 0xFF]); }
        code.Add(0x60);
        return PetSysProgram.Build([.. code], address == 0 ? null : address);
    }

    private static string Screen(PetMachine machine) => string.Join('\n', machine.ReadTextScreen());
}
