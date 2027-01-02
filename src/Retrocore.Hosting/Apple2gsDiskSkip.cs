// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  Takes the waits out of an Apple IIgs's floppy disk transfers: in its firmware for 3.5-inch disks, which GS/OS and
///  ProDOS 8 use too, and for 5.25-inch ones in the code that <see cref="Apple2DiskSkip"/> knows.
/// </summary>
/// <param name="target">The machine.</param>
/// <remarks>
///  <para>
///   The firmware (<c>System/Apple2gsDisk35.asm</c>) reads address fields until the one of its block's sector comes by,
///   and then that sector's data. As it starts to look for a field, this turns the disk to just before the sector's, and
///   the firmware reads both fields itself. It has the drive ready, and the head's steps done, as the firmware waits for
///   them, and leaves a millisecond of each of the firmware's delays while the motor turns, but for one that began before
///   the motor was seen to.
///  </para>
/// </remarks>
internal sealed class Apple2gsDiskSkip(Apple2gsDebugTarget target) : IDiskSkip
{
    private const byte FirmwareBank = 0xFF;

    // Any byte, in the code patterns: part of an address, or a place on the direct page.
    private const short Any = -1;

    // The firmware's variable for the sector it wants.
    private const uint WantedSector = 0xE1_0F2A;

    // Its variable for the mark that starts an address field, last byte first, which a program can change.
    private const uint AddressMark = 0xE1_0F69;

    // How far after the call for an address field the caller compares the sector.
    private const int CompareLimit = 80;

    // A run of transfers ends this long after the last.
    private const int RunSeconds = 3;

    // The slot 6 ROM's delay for each step of the head.
    private const byte StepDelay = 0x56;

    // ReadAddressDefault, once the drive is ready: LDA #7, STA SearchPages, LDY #158, LDX #MARK_SIZE - 1.
    private static ReadOnlySpan<short> AddressSearch => [0xA9, 0x07, 0x85, Any, 0xA0, 0x9E, 0xA2, 0x02];

    private static ReadOnlySpan<short> OrdinaryMark => [0x96, 0xAA, 0xD5];

    // What TransferBlock does with the field: LDA FieldSector, CMP Sector.
    private static ReadOnlySpan<short> SectorCompare => [0xAD, 0x33, 0x0F, 0xCD, 0x2A, 0x0F];

    // WaitReady::Poll: BIT Iwm::ReadMode, BMI.
    private static ReadOnlySpan<short> ReadyPoll => [0x2C, 0xEE, 0xC0, 0x30];

    // StepHead::WaitStep: JSR SenseLine::ReadSense, BPL WaitStep, DEX, BNE StepHead.
    private static ReadOnlySpan<short> StepPoll => [0x20, Any, Any, 0x10, 0xFB, 0xCA, 0xD0, 0xF3];

    // Wait, where the milliseconds are in A: STA Milliseconds, LDA SpeedRegister, PHA, AND #, STA SpeedRegister, LDA #100.
    private static ReadOnlySpan<short> Delay => [0x85, Any, 0xAD, 0x36, 0xC0, 0x48, 0x29, 0x7F, 0x8D, 0x36, 0xC0, 0xA9, 0x64];

    // StartDisk525's step of a 5.25-inch head, with its delay in A: PHP, SEI, JSR, PLP, DEY, BPL.
    private static ReadOnlySpan<short> HeadDelay => [0x08, 0x78, 0x20, Any, Any, 0x28, 0x88, 0x10];

    private readonly Apple2gsMachine _machine = target.Machine;
    private readonly Apple2DiskSkip _disks525 = new(new Apple2gsDiskHost(target));
    private IDevice? _shortened;
    private ulong _shortenedUntil;
    private ulong _idleAt;
    private (IDevice Drive, DiskHead Head, byte Sector)? _sought;
    private ulong _soughtUntil;

    /// <inheritdoc/>
    public bool MaySkip
    {
        get
        {
            bool may525 = _disks525.MaySkip;
            if (Turning35() is not null) { return true; }
            _idleAt = target.MachineTicks;
            return may525;
        }
    }

    /// <inheritdoc/>
    public bool TryComplete(out IDevice? device)
    {
        device = null;
        if (!_machine.Processor.IsInstructionBoundary || target.IsHeld) { return false; }
        W65C816Registers registers = _machine.Processor.Registers;
        if (registers.ProgramBank != FirmwareBank) { return _disks525.TryComplete(out device); }
        uint at = ((uint)FirmwareBank << 16) | registers.ProgramCounter;
        if (!Shorten(at, registers) || Turning35() is not { } drive) { return false; }

        // One report does for a run of transfers.
        ulong now = target.MachineTicks;
        if (!ReferenceEquals(_shortened, drive) || now >= _shortenedUntil) { device = drive; }
        _shortened = drive;
        _shortenedUntil = now + (ulong)(target.MachineHertz * RunSeconds);
        return false;
    }

    /// <inheritdoc/>
    public bool IsPending(IDevice device) => device is DiskPort35Drive
        ? (ReferenceEquals(_shortened, device) && target.MachineTicks < _shortenedUntil)
            || (ReferenceEquals(Turning35(), device) && target.MachineTicks - _idleAt < (ulong)(target.MachineHertz / 10))
        : _disks525.IsPending(device);

    // Most instructions cost one look, at the opcode.
    private bool Shorten(uint at, W65C816Registers registers) => _machine.Bus.Peek(at) switch
    {
        0xA9 => Matches(at, AddressSearch) && Turn(registers),
        0x2C => Matches(at, ReadyPoll) && Settle(),
        0x20 => Matches(at, StepPoll) && Settle(),
        0x85 => Matches(at, Delay) && Turning35()?.Running() is not null && Wait(registers),
        0x08 => (byte)registers.Accumulator == StepDelay && Matches(at, HeadDelay) && StepSooner(registers),
        _ => false
    };

    // Turns the disk to the sector that the caller compares the field's with, or for another caller to the next one.
    // A program's own marks are left to the firmware.
    private bool Turn(W65C816Registers registers)
    {
        if (Turning35() is not { } device
            || device.Running() is not { } drive
            || !Matches(AddressMark, OrdinaryMark))
        {
            return false;
        }

        uint caller = ((uint)FirmwareBank << 16) | (uint)((Stacked(1) | (Stacked(2) << 8)) + 1);
        for (uint i = 0; i < CompareLimit; i++)
        {
            if (!Matches(caller + i, SectorCompare)) { continue; }

            // If the firmware looks for the same one again so soon, that one didn't read, and there may be another with
            // its number, so it looks in its own time.
            byte sector = _machine.Bus.Peek(WantedSector);
            (IDevice, DiskHead, byte) sought = (device, device.Head, sector);
            ulong now = target.MachineTicks;
            if (_sought == sought && now < _soughtUntil) { return false; }
            _sought = sought;
            _soughtUntil = now + (ulong)(target.MachineHertz / 4);
            return drive.TurnToSector(sector);
        }

        return drive.TurnToAddress(isMfm: false);

        // In emulation mode the stack stays in page one.
        byte Stacked(uint offset)
        {
            uint stack = registers.StackPointer;
            return _machine.Bus.Peek(registers.Emulation
                ? 0x0100 | ((stack + offset) & 0xFF)
                : (stack + offset) & 0xFFFF);
        }
    }

    // This is a 5.25-inch drive's, which the search that comes after it reports.
    private bool StepSooner(W65C816Registers registers)
    {
        Wait(registers);
        return false;
    }

    private bool Settle()
    {
        if (Turning35()?.Running() is not { } drive) { return false; }
        drive.Settle();
        return true;
    }

    // Leaves one turn of a delay that A counts.
    private bool Wait(W65C816Registers registers)
    {
        if ((byte)registers.Accumulator == 1) { return false; }
        _machine.Processor.Registers = registers with { Accumulator = (ushort)((registers.Accumulator & 0xFF00) | 1) };
        return true;
    }

    // The 3.5-inch drive whose motor runs, the one that is on if both do.
    private DiskPort35Drive? Turning35()
    {
        DiskPort35Drive? turning = null;
        IReadOnlyList<IDevice> devices = target.Devices.Installed;
        for (int i = 0; i < devices.Count; i++)
        {
            if (devices[i] is not DiskPort35Drive drive || drive.Activity == DeviceActivity.Idle) { continue; }
            if (drive.Head.Selected) { return drive; }
            turning ??= drive;
        }

        return turning;
    }

    private bool Matches(uint at, ReadOnlySpan<short> code)
    {
        for (int i = 0; i < code.Length; i++)
        {
            if (code[i] != Any && _machine.Bus.Peek(at + (uint)i) != code[i]) { return false; }
        }

        return true;
    }
}
