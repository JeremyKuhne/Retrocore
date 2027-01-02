// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Commodore.Vic20;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  A Commodore 64, VIC-20 or PET with a drive, run under its media speeds, which counts what Skip did.
/// </summary>
internal sealed class SerialDiskComputer
{
    private readonly IDebugTarget _target;
    private readonly MediaSpeedPolicy _speed;
    private readonly Func<byte, bool> _type;
    private readonly Func<bool> _isTyping;
    private readonly Func<string[]> _screen;
    private readonly Func<ushort, byte> _peek;
    private readonly CommodoreFloppyDrive _drive;
    private readonly int _cursorRow = 0xD6;

    /// <summary>
    ///  Makes a machine at power-on.
    /// </summary>
    /// <param name="computer">
    ///  <c>c64-1</c> to <c>c64-3</c> by the kernal's revision, <c>c64-pal</c>, <c>vic20</c>, <c>vic20-pal</c>, or a PET
    ///  by its BASIC, <c>pet-2</c> or <c>pet-4</c>, or <c>pet-other</c> with a kernal that isn't Commodore's.
    /// </param>
    /// <param name="drive">
    ///  The VIC-20's drive, <c>1541</c> or <c>1540</c>, or a PET's, <c>4040-1</c> for a 4040 with the first revision of its
    ///  DOS; otherwise it is one with the second.
    /// </param>
    /// <param name="otherDos">Whether the 64's or PET's drive has a DOS that isn't Commodore's.</param>
    internal SerialDiskComputer(string computer, string drive = "1541", bool otherDos = false)
    {
        if (computer.StartsWith("c64", StringComparison.Ordinal))
        {
            int revision = computer[^1] is >= '1' and <= '3' ? computer[^1] - '0' : 3;
            C64Machine machine = C64MachineTests.Machine(
                computer == "c64-pal" ? VicIIModel.Mos6569 : VicIIModel.Mos6567R8,
                revision);

            _drive = machine.AddDisk(otherDos ? OtherDos() : C64DiskTests.DriveRoms()).Drive;
            _type = code => machine.Keyboard.Type(code);
            _isTyping = () => machine.Keyboard.IsTyping;
            _screen = machine.ReadTextScreen;
            _peek = machine.Bus.Peek;
            _target = new C64DebugTarget(machine);
        }
        else if (computer.StartsWith("pet", StringComparison.Ordinal))
        {
            PetModel model = computer == "pet-2" ? PetModel.Pet2001Basic2 : PetModel.Pet4032;
            PetRoms computerRoms = PetMachineTests.Roms(model);
            if (computer == "pet-other")
            {
                computerRoms = new(SwapLetters(computerRoms.Image, "EARCHING"u8), computerRoms.Characters);
            }

            Cbm4040Roms roms = drive == "4040-1"
                ? Cbm4040SdkModules.BuildRoms(revision: 1)
                : PetMachineTests.Drive4040Roms();

            if (otherDos) { roms = new(SwapLetters(roms.Dos, "CHANNE"u8), roms.Controller, roms.Gcr); }
            PetMachine machine = new(computerRoms, model, 32, roms);
            _drive = machine.Disks[0].Drive0;
            _type = code => machine.Keyboard.Type(code);
            _isTyping = () => machine.Keyboard.IsTyping;
            _cursorRow = 0xD8;
            _screen = machine.ReadTextScreen;
            _peek = machine.Bus.Peek;
            _target = new PetDebugTarget(machine);
        }
        else
        {
            (Vic20Machine machine, Cbm1541 unit) = Vic20DiskTests.Machine(
                drive,
                computer == "vic20-pal" ? VicVideoStandard.Pal : VicVideoStandard.Ntsc);

            _drive = unit.Drive;
            _type = code => machine.Keyboard.Type(code);
            _isTyping = () => machine.Keyboard.IsTyping;
            _screen = machine.ReadTextScreen;
            _peek = machine.Bus.Peek;
            _target = new Vic20DebugTarget(machine);
        }

        _speed = new(_target);
    }

    /// <summary>
    ///  Gets how many transfers were skipped.
    /// </summary>
    internal int Skips { get; private set; }

    /// <summary>
    ///  Gets whether the last load was ever reported as a fallback from Skip.
    /// </summary>
    internal bool FellBack { get; private set; }

    /// <summary>
    ///  Gets how many cycles the last load took, from the start of typing it.
    /// </summary>
    internal ulong LoadCycles { get; private set; }

    /// <summary>
    ///  Gets whether the host lets transfers skip.
    /// </summary>
    internal bool AllowSkip { get; init; } = true;

    /// <summary>
    ///  Puts a disk in the drive, and waits for BASIC to start.
    /// </summary>
    /// <param name="disk">The disk.</param>
    internal void Insert(CommodoreDisk disk)
    {
        _drive.Insert(disk, "disk", "G64");
        WaitForReady();
        Settle();
    }

    /// <summary>
    ///  Types a load and runs it to its end.
    /// </summary>
    /// <param name="command">The command, with its RETURN.</param>
    /// <param name="speed">The disk speed, which stays.</param>
    /// <param name="cycles">How long to run one that doesn't end, or 0 for one that does.</param>
    internal void Load(string command, MediaSpeed speed, int cycles = 0)
    {
        _speed.Apply((MediaSpeed.Fast, speed));
        FellBack = false;
        ulong before = _target.CycleCount;
        if (cycles == 0) { Run(command); }
        else
        {
            Type(command);
            Cycles(cycles);
        }

        LoadCycles = _target.CycleCount - before;
    }

    /// <summary>
    ///  Types lines, and runs until the last is done.
    /// </summary>
    /// <param name="text">The lines.</param>
    internal void Run(string text)
    {
        Type(text);
        Cycles(200_000);
        WaitForReady();
    }

    private void Type(string text)
    {
        foreach (char c in text)
        {
            _type((byte)c).Should().BeTrue();
            if (c == '\r')
            {
                while (_isTyping()) { Cycles(1000); }
            }
        }
    }

    /// <summary>
    ///  Runs until the drive has stopped the motor that power-on started.
    /// </summary>
    internal void Settle()
    {
        ulong limit = _target.CycleCount + 20_000_000;
        while (_drive.Motor)
        {
            _target.CycleCount.Should().BeLessThan(limit, "the motor stops");
            Cycles(20_000);
        }
    }

    /// <summary>
    ///  Reads memory as the processor would.
    /// </summary>
    /// <param name="address">The first address.</param>
    /// <param name="count">How many bytes.</param>
    /// <returns>The bytes.</returns>
    internal byte[] Peek(int address, int count) =>
        [.. Enumerable.Range(address, count).Select(at => _peek((ushort)at))];

    /// <summary>
    ///  Reads the text on the screen.
    /// </summary>
    /// <returns>Its lines.</returns>
    internal string Screen() => string.Join('\n', _screen()).TrimEnd();

    private void WaitForReady()
    {
        ulong limit = _target.CycleCount + 90_000_000;
        while (!IsReady())
        {
            _target.CycleCount.Should().BeLessThan(limit, $"READY. comes:\n{Screen()}");
            Cycles(20_000);
        }

        // BASIC prints it before it has relinked the program.
        Cycles(100_000);

        // Whether the line above the kernal's cursor row is the prompt.
        bool IsReady()
        {
            string[] lines = _screen();
            int row = _peek((ushort)_cursorRow);
            return row > 0 && row < lines.Length && lines[row - 1].StartsWith("READY.", StringComparison.Ordinal);
        }
    }

    private void Cycles(int cycles)
    {
        for (; cycles > 0; cycles -= 1000)
        {
            if (_speed.RunCycles(Math.Min(cycles, 1000), AllowSkip) is { } device)
            {
                device.Should().BeSameAs(_drive);
                Skips++;
            }

            FellBack |= _speed.FallBack(tape: false, AllowSkip) is not null;
        }
    }

    // The 1541's DOS with two letters of a message swapped, so its checksum still passes.
    private static Cbm1541Roms OtherDos()
    {
        Cbm1541Roms roms = C64DiskTests.DriveRoms();
        return new(roms.Low, SwapLetters(roms.High, "BM DOS"u8));
    }

    private static byte[] SwapLetters(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> message)
    {
        byte[] other = rom.ToArray();
        int at = other.AsSpan().IndexOf(message);
        at.Should().BePositive();
        (other[at], other[at + 1]) = (other[at + 1], other[at]);
        return other;
    }
}
