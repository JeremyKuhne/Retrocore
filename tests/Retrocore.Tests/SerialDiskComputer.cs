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
///  A Commodore 64 or VIC-20 with a drive, run under its media speeds, which counts what Skip did.
/// </summary>
internal sealed class SerialDiskComputer
{
    private readonly IDebugTarget _target;
    private readonly MediaSpeedPolicy _speed;
    private readonly CommodoreKeyboard _keyboard;
    private readonly Func<string[]> _screen;
    private readonly Func<ushort, byte> _peek;
    private readonly Cbm1541 _drive;

    /// <summary>
    ///  Makes a machine at power-on.
    /// </summary>
    /// <param name="computer">
    ///  <c>c64-1</c> to <c>c64-3</c> by the kernal's revision, <c>c64-pal</c>, <c>vic20</c> or <c>vic20-pal</c>.
    /// </param>
    /// <param name="drive">The VIC-20's drive, <c>1541</c> or <c>1540</c>.</param>
    /// <param name="otherDos">Whether the 64's drive has a DOS that isn't Commodore's.</param>
    internal SerialDiskComputer(string computer, string drive = "1541", bool otherDos = false)
    {
        if (computer.StartsWith("c64", StringComparison.Ordinal))
        {
            int revision = computer[^1] is >= '1' and <= '3' ? computer[^1] - '0' : 3;
            C64Machine machine = C64MachineTests.Machine(
                computer == "c64-pal" ? VicIIModel.Mos6569 : VicIIModel.Mos6567R8,
                revision);

            _drive = machine.AddDisk(otherDos ? OtherDos() : C64DiskTests.DriveRoms());
            _keyboard = machine.Keyboard;
            _screen = machine.ReadTextScreen;
            _peek = machine.Bus.Peek;
            _target = new C64DebugTarget(machine);
        }
        else
        {
            (Vic20Machine machine, Cbm1541 unit) = Vic20DiskTests.Machine(
                drive,
                computer == "vic20-pal" ? VicVideoStandard.Pal : VicVideoStandard.Ntsc);

            _drive = unit;
            _keyboard = machine.Keyboard;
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
        _drive.Drive.Insert(disk, "disk", "G64");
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
            _keyboard.Type((byte)c).Should().BeTrue();
            if (c == '\r')
            {
                while (_keyboard.IsTyping) { Cycles(1000); }
            }
        }
    }

    /// <summary>
    ///  Runs until the drive has stopped its motor, and a skip's effect on reports is over.
    /// </summary>
    internal void Settle() => Cycles(4_000_000);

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

        // Whether the line above the kernal's cursor row, at $D6, is the prompt.
        bool IsReady()
        {
            string[] lines = _screen();
            int row = _peek(0xD6);
            return row > 0 && row < lines.Length && lines[row - 1].StartsWith("READY.", StringComparison.Ordinal);
        }
    }

    private void Cycles(int cycles)
    {
        for (; cycles > 0; cycles -= 1000)
        {
            if (_speed.RunCycles(Math.Min(cycles, 1000), AllowSkip) is { } device)
            {
                device.Should().BeSameAs(_drive.Drive);
                Skips++;
            }

            FellBack |= _speed.FallBack(tape: false, AllowSkip) is not null;
        }
    }

    // The 1541's DOS with two letters of a message swapped, so its checksum still passes.
    private static Cbm1541Roms OtherDos()
    {
        Cbm1541Roms roms = C64DiskTests.DriveRoms();
        byte[] high = roms.High.ToArray();
        int at = high.AsSpan().IndexOf("BM DOS"u8);
        at.Should().BePositive();
        (high[at], high[at + 1]) = (high[at + 1], high[at]);
        return new(roms.Low, high);
    }
}
