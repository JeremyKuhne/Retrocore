// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class PcjrDebugTarget
{
    /// <summary>
    ///  The most seconds that <see cref="BootForProgram"/> runs, more than the BIOS takes when the memory test is out.
    /// </summary>
    internal const double ReadySeconds = 4;

    private const string RomVariable = "RETROCORE_PCJR_ROMS";
    private const string RomFolder = "pcjr-roms/extract";

    // The dumps by MAME's names.
    private const string RomSet = "ibmpcjr";
    private const string BiosName = "bios.rom";
    private const string CharactersName = "cga.chr";

    // The BIOS's RESET_FLAG and what Ctrl+Alt+Del puts there, with which the BIOS clears the memory and doesn't test it.
    private const uint ResetFlagAddress = 0x472;
    private const int WarmReset = 0x1234;

    // The interrupts by which the BIOS starts the machine: INT 19h sets the 40-column screen, and then resets the diskette
    // with INT 13h or, with no diskette drive, goes on to INT 18h, a cartridge or Cassette BASIC.
    private const int DiskInterrupt = 0x13;
    private const int BasicInterrupt = 0x18;
    private const int BootstrapInterrupt = 0x19;

    /// <summary>
    ///  Builds a PCjr from a launch's arguments: its ROMs, the memory in <c>ramKilobytes</c>, <c>64</c> or <c>128</c>
    ///  (the default), the <c>floppyDrives</c>, <c>none</c> or <c>360</c> (the default), the disk in <c>disks</c>, with
    ///  <c>fastDisk</c> false to run it at its own speed, the images of the left and the right slot's cartridges in
    ///  <c>cartridge</c> and <c>cartridge2</c>, a <c>cassette</c>, <c>.wav</c>, with <c>fastCassette</c> false to play
    ///  it at its own speed, a <c>printer</c>, the <c>sound</c>, <c>speaker</c> (the default) or <c>off</c>, and
    ///  <c>controllers</c> false to leave game controllers out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are MAME's <c>ibmpcjr</c> set's, the BIOS with Cassette BASIC and the character generator, in
    ///   <c>romDirectory</c>, <c>RETROCORE_PCJR_ROMS</c> or the cache's <c>pcjr-roms/extract</c> folder, or in the set's
    ///   folder of it. The SDK has source only for Cassette BASIC, which isn't enough to start it.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static PcjrDebugTarget Launch(JsonObject args)
    {
        if (args.String("model") is { Length: > 0 } model)
        {
            throw new ArgumentException($"There is one model of the PCjr: leave out model, which is {model}.");
        }

        int kilobytes = args.Int("ramKilobytes") ?? 128;
        if (kilobytes is not (64 or 128))
        {
            throw new ArgumentException($"ramKilobytes is 64 or 128, not {kilobytes}.");
        }

        string?[] disks = args.ImagePaths("disks", "PC-DOS.img");
        bool hasDrive = args.String("floppyDrives") switch
        {
            null or "" or "auto" or "360" => true,
            "none" => false,
            string other => throw new ArgumentException($"floppyDrives is none or 360, the PCjr's one drive, not {other}.")
        };

        if (disks.Length > (hasDrive ? 1 : 0))
        {
            throw new ArgumentException($"There are {disks.Length} disks for {(hasDrive ? "one floppy drive" : "no drives")}.");
        }

        PcjrMachine machine = new(
            Roms(args),
            new() { RamKilobytes = kilobytes, HasDisketteDrive = hasDrive, HasPrinterAttachment = true });

        if (machine.Bus.Printer is { } printer) { LaunchPrinter.Connect(args, printer.Port); }
        PcjrDebugTarget target = new(machine)
        {
            FastDisk = args.Bool("fastDisk") ?? true,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        if (disks is [{ } disk] && target.BootDrive is { } drive) { FloppyMedia.Insert(drive, disk, FloppyFamily.Pc); }
        foreach (ICartridgeSlot<PcjrCartridge> slot in machine.CartridgeSlots)
        {
            if (args.String(slot.Id) is { } cartridge) { Insert(slot, cartridge, expectedHash: null); }
        }

        if (args.String("cassette") is { } path)
        {
            (LevelTape tape, string full) = TapeMedia.LoadLevels(path);
            machine.CassetteDrive.Play(tape, full);
        }

        target.SetSound(args.String("sound") ?? "speaker");
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
        return target;
    }

    /// <summary>
    ///  What a launch's ROMs lack, or <see langword="null"/> when they are there.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The message, without its full stop.</returns>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            Roms(args);
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    // Reads the image before the slot changes, so one that can't be leaves the cartridge in it.
    private static void Insert(ICartridgeSlot<PcjrCartridge> slot, string path, string? expectedHash)
    {
        (string full, byte[] bytes, string format, string hash) = MediaActions.CartridgeImage(path, expectedHash);
        slot.Insert(new(bytes), full, format, board: null, full, hash);
    }

    private static PcjrRoms Roms(JsonObject args)
    {
        (PcjrRoms roms, _) = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LaunchRoms.Load(
                () => new PcjrRoms(
                    File.ReadAllBytes(PcLaunch.Chip(directory, RomSet, BiosName)),
                    File.ReadAllBytes(PcLaunch.Chip(directory, RomSet, CharactersName))),
                $"MAME's {RomSet} set unzipped, in its folder or alone"),
            () => throw new MissingRomsException(
                $"The PCjr needs its ROMs, MAME's {RomSet} set, as the SDK has no build of them: set romDirectory or "
                    + $"{RomVariable} to a folder with {BiosName} and {CharactersName}, or with a folder {RomSet} that has "
                    + "them."));

        return roms;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the BIOS sets up its vectors and the screen.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It leaves the memory test out, as the BIOS does after Ctrl+Alt+Del.
    ///  </para>
    /// </remarks>
    /// <param name="seconds">The emulated seconds.</param>
    /// <exception cref="ArgumentException">The processor waits for good.</exception>
    internal void Boot(double seconds)
    {
        if (seconds <= 0) { return; }
        PassMemoryTest();
        _machine.Run((ulong)(seconds * PcTiming.ClockHertz));
        FinishInstruction();
    }

    /// <summary>
    ///  Runs the machine as <see cref="Boot"/> does, to where the BIOS has done its tests, set the
    ///  40-column screen and is about to start a diskette, a cartridge or Cassette BASIC, or for
    ///  <see cref="ReadySeconds"/> when it doesn't get there.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Cassette BASIC puts a routine of its own on the keyboard's interrupt, which takes Esc as the first key for a
    ///   call of the ROM's Keyboard Adventure and never comes back, so a program starts before it.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">The processor waits for good.</exception>
    internal void BootForProgram()
    {
        PassMemoryTest();
        long most = (long)(ReadySeconds * PcTiming.ClockHertz);
        while (most-- > 0 && !IsAtRoutine(BootstrapInterrupt)) { _machine.StepCycle(); }
        while (most-- > 0 && !IsAtRoutine(DiskInterrupt) && !IsAtRoutine(BasicInterrupt)) { _machine.StepCycle(); }
        FinishInstruction();
    }

    // Whether the next instruction is the first of the interrupt's routine.
    private bool IsAtRoutine(int interrupt)
    {
        if (!_machine.Processor.IsInstructionBoundary) { return false; }
        uint vector = (uint)interrupt * 4;
        int offset = Peek(vector) | (Peek(vector + 1) << 8);
        int segment = Peek(vector + 2) | (Peek(vector + 3) << 8);
        return segment != 0 && CodeSegment == segment && _machine.Processor.Registers.IP == offset;
    }

    // Runs to the end of the instruction, or to a halt.
    private void FinishInstruction()
    {
        int most = PcTiming.ClockHertz;
        while (!_machine.Processor.IsInstructionBoundary && !_machine.Processor.IsHalted && most-- > 0)
        {
            _machine.StepCycle();
        }

        Stepper.Forget();
        if (!_machine.Processor.IsInstructionBoundary && !_machine.Processor.IsHalted)
        {
            throw new ArgumentException("A read of the sound chip's port stopped the 8088 before the program was loaded.");
        }
    }

    /// <summary>
    ///  Has the BIOS leave the memory test out, as <see cref="Boot"/> says, when the machine is at power-on.
    /// </summary>
    internal void PassMemoryTest()
    {
        Poke(ResetFlagAddress, WarmReset & 0xFF);
        Poke(ResetFlagAddress + 1, WarmReset >> 8);
    }
}
