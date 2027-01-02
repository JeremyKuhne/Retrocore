// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  Takes the waits out of the 5.25-inch disk transfers of an Apple II, IIgs or III: for a sector to come
///  around, for the head to step and settle, and for the motor to come up to speed.
/// </summary>
/// <param name="host">The machine's side.</param>
/// <remarks>
///  <para>
///   DOS 3.3's RWTS (<c>Dos/*.asm</c> is its source), the Disk II boot ROM (<c>DiskII/Boot.asm</c>), ProDOS 8's Disk II
///   driver and loader, as they are on its disks, and the Apple III's boot ROM and SOS all read a sector by waiting until
///   its address field comes by. As each starts to look, this turns the disk to just before the field. The program then
///   reads the field and the data itself, so an error, a write, a wrong track or a damaged sector does what it always
///   does, and nothing but the disk's angle differs.
///  </para>
///  <para>
///   Their delays count A down, a turn at a time. This leaves the last turn to run, and adds the others to the count of
///   the motor's running time that DOS and ProDOS keep in the same loop.
///  </para>
///  <para>
///   The code is known by its instructions, wherever it is: DOS, ProDOS and SOS run from RAM, and ProDOS has moved
///   its driver about. A program that reads with code of its own, such as a game's fast loader, runs as in Fast.
///  </para>
/// </remarks>
internal sealed class Apple2DiskSkip(IApple2DiskHost host) : IDiskSkip
{
    private const int StackPage = 0x0100;

    // Any byte, in the code patterns: part of an address or a slot.
    private const short Any = -1;

    // The boot ROM's Sector, for which a copy of its reader in ProDOS's loader looks too.
    private const int BootSector = 0x3D;

    // DOS 3.3: Rwts::IobPointer, and the sector's place in the block it points to.
    private const int IobPointer = 0x48;
    private const int IobSector = 5;

    // From DOS's TryAddress to where it looks the wanted sector up in PhysicalSectors, and to the table's address there.
    private const int DosLookup = 0x65;
    private const int DosTable = 6;

    // How far after the call for an address field the Apple III's ROM and SOS compare the sector.
    private const int RomLookup = 100;

    // DiskII/Boot.asm, ReadSector: CLC, PHP, and the wait for the D5 of an address field.
    private static ReadOnlySpan<short> BootSearch => [0x18, 0x08, 0xBD, 0x8C, 0xC0, 0x10, 0xFB, 0x49, 0xD5, 0xD0];

    // The same in ProDOS's loader, which counts the nibbles.
    private static ReadOnlySpan<short> LoaderSearch =>
        [0x18, 0x08, 0x88, 0xF0, Any, 0xBD, 0x8C, 0xC0, 0x10, 0xFB, 0x49, 0xD5, 0xD0];

    // The IIc's (System/Apple2cFirmware/DiskBoot.asm, FindAddress): CLC, PHP, PLP, LDX SlotTimes16, DEC Retries, BNE.
    private static ReadOnlySpan<short> PortSearch => [0x18, 0x08, 0x28, 0xA6, 0x2B, 0xC6, Any, 0xD0];

    // Dos/Rwts2.asm, TryAddress: LDX SlotTimes16, JSR ReadAddressField, BCC CheckTrack, DEC RetriesLeft, BPL TryAddress.
    private static ReadOnlySpan<short> DosSearch =>
        [0xAE, 0xF8, 0x05, 0x20, Any, Any, 0x90, 0x24, 0xCE, 0x78, 0x05, 0x10, 0xF3];

    // RightVolume: LDY #Iob::SECTOR, LDA (IobPointer),Y, TAY, LDA PhysicalSectors,Y, CMP FoundSector.
    private static ReadOnlySpan<short> DosWanted => [0xA0, IobSector, 0xB1, IobPointer, 0xA8, 0xB9, Any, Any, 0xC5, 0x2D];

    // ProDOS's driver: the same search, LDX slot, JSR, BCC, DEC retries, BPL.
    private static ReadOnlySpan<short> ProDosSearch => [0xA6, 0x3E, 0x20, Any, Any, 0x90, Any, 0xCE, Any, Any, 0x10, 0xF4];

    // Where its BCC goes: LDY the track found, CPY the track wanted, BEQ.
    private static ReadOnlySpan<short> ProDosTrack => [0xAC, Any, Any, 0xCC, Any, Any, 0xF0];

    // And where that BEQ goes: LDA the sector found, CMP the sector wanted, BNE.
    private static ReadOnlySpan<short> ProDosSector => [0xAD, Any, Any, 0xCD, Any, Any, 0xD0];

    // The Apple III's boot ROM (Apple3/Roms/BootRom.asm), RDADR16, which SOS's driver calls too: LDY #$FC, STY COUNT, INY,
    // BNE, INC COUNT, BEQ.
    private static ReadOnlySpan<short> RomSearch => [0xA0, 0xFC, 0x84, Any, 0xC8, 0xD0, 0x04, 0xE6, Any, 0xF0];

    // What the ROM's REGRWTS does with the field: LDA SECT, CMP IBSECT, BNE.
    private static ReadOnlySpan<short> RomWanted => [0xA5, 0x98, 0xC5, Any, 0xD0];

    // And SOS's FINDSECT: LDA SECTOR, CMP CSSTV+1, BEQ.
    private static ReadOnlySpan<short> SosWanted => [0xA5, Any, 0xC5, 0x98, 0xF0];

    // Dos/MsWait.asm, DiskII::Wait, and the Apple III's MSWAIT, which counts up MotorTime in page zero.
    private static ReadOnlySpan<short> DosWait =>
        [0xA2, 0x11, 0xCA, 0xD0, 0xFD, 0xE6, Any, 0xD0, 0x02, 0xE6, Any, 0x38, 0xE9, 0x01, 0xD0, 0xF0, 0x60];

    // ProDOS's, whose count is in its own memory.
    private static ReadOnlySpan<short> ProDosWait =>
    [
        0xA2, 0x11, 0xCA, 0xD0, 0xFD, 0xEE, Any, Any, 0xD0, 0x03, 0xEE, Any, Any, 0x38, 0xE9, 0x01, 0xD0, 0xEE, 0x60
    ];

    // The ProDOS loader's, which counts nothing, takes off one more at first without a carry, and then loads the slot.
    private static ReadOnlySpan<short> LoaderWait =>
        [0xA2, 0x11, 0xCA, 0xD0, 0xFD, 0xE9, 0x01, 0xD0, 0xF7, 0xA6, 0x2B, 0x60];

    // The Monitor's WAIT.
    private static ReadOnlySpan<short> MonitorWait => [0x38, 0x48, 0xE9, 0x01, 0xD0, 0xFC, 0x68, 0xE9, 0x01, 0xD0, 0xF6, 0x60];

    // The IIc Plus's, which goes on in its other ROM bank: NOP, JMP.
    private static ReadOnlySpan<short> PlusWait => [0xEA, 0x4C, 0xEE, 0xC2];

    // The boot ROMs' step of the head: LDA #STEP_DELAY, JSR the Monitor's WAIT, DEY, BPL.
    private static ReadOnlySpan<short> BootStep => [0xA9, 0x56, 0x20, 0xA8, 0xFC, 0x88, 0x10, 0xEB];

    // Dos/Rwts1.asm, WaitForMotor: a delay and INC MotorCount until the count comes to 0.
    private static ReadOnlySpan<short> DosMotor =>
        [0xA0, 0x12, 0x88, 0xD0, 0xFD, 0xE6, Any, 0xD0, 0xF7, 0xE6, Any, 0xD0, 0xF3];

    // The Apple III's boot ROM, MOTOF: the same, until the count is no longer negative.
    private static ReadOnlySpan<short> RomMotor =>
        [0xA0, 0x12, 0x88, 0xD0, 0xFD, 0xE6, Any, 0xD0, 0xF7, 0xE6, Any, 0x30, 0xF3];

    // ProDOS's: LDA #1, JSR its delay, LDA the count's high byte, BMI.
    private static ReadOnlySpan<short> ProDosMotor => [0xA9, 0x01, 0x20, Any, Any, 0xAD, Any, Any, 0x30, 0xF6];

    private IDevice? _shortened;
    private ulong _shortenedUntil;
    private (IDevice Drive, double Track, byte Sector)? _sought;
    private ulong _soughtUntil;
    private ulong _idleAt;

    /// <inheritdoc/>
    public bool MaySkip
    {
        get
        {
            bool idle = true;
            IReadOnlyList<IDevice> devices = host.Devices;
            for (int i = 0; i < devices.Count; i++) { idle &= !Turns(devices[i]); }
            if (idle) { _idleAt = host.Ticks; }
            return !idle;
        }
    }

    /// <inheritdoc/>
    public bool TryComplete(out IDevice? device)
    {
        device = null;
        if (!host.IsAtInstruction) { return false; }
        ushort at = host.ProgramCounter;
        if (!Shorten(at) || Turning() is not { } drive) { return false; }

        // One report does for a run of transfers: until the drive has had time to stop.
        ulong now = host.Ticks;
        if (!ReferenceEquals(_shortened, drive) || now >= _shortenedUntil) { device = drive; }
        _shortened = drive;
        _shortenedUntil = now + (ulong)(host.Hertz * 2);
        return false;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A host that runs in batches looks at each instruction only from the batch after the motor starts.
    ///  </para>
    /// </remarks>
    public bool IsPending(IDevice device) =>
        (ReferenceEquals(_shortened, device) && host.Ticks < _shortenedUntil)
            || (Turns(device) && host.Ticks - _idleAt < (ulong)(host.Hertz / 10));

    // Each of the patterns starts with an opcode of its own, or nearly, so most instructions cost one look.
    private bool Shorten(ushort at) => Peek(at) switch
    {
        0x18 => (Matches(at, BootSearch) || Matches(at, PortSearch) || Matches(at, LoaderSearch)) && Seek(Peek(BootSector)),
        0xAE => Matches(at, DosSearch) && Matches(at + DosLookup, DosWanted) && Seek(DosSector(at)),
        0xA6 => Matches(at, ProDosSearch) && ProDosWanted(at) is { } sector && Seek(sector),
        0xA2 => (Matches(at, DosWait) && Wait(Peek(at + 6), Peek(at + 10)))
            || (Matches(at, ProDosWait) && Wait(Word(at + 6), Word(at + 11)))
            || (Matches(at, LoaderWait) && Wait(last: host.HasCarry ? (byte)1 : (byte)2)),
        0x38 => Matches(at, MonitorWait) && Matches(Caller() - 5, BootStep) && Wait(),
        0xEA => Matches(at, PlusWait) && Matches(Caller() - 5, BootStep) && Wait(),
        0xA0 => ((Matches(at, DosMotor) || Matches(at, RomMotor)) && FinishCount(Peek(at + 6), Peek(at + 10)))
            || (Matches(at, RomSearch) && WantedAfter(Caller()) is { } sector && Seek(sector)),
        0xA9 => Matches(at, ProDosMotor)
            && Word(at + 3) is var wait
            && Matches(wait, ProDosWait)
            && Word(wait + 11) == Word(at + 6)
            && FinishCount(Word(wait + 6), Word(wait + 11)),
        _ => false
    };

    private byte DosSector(ushort at) => Peek(Word(at + DosLookup + DosTable) + Peek(Word(IobPointer) + IobSector));

    private byte? ProDosWanted(ushort at)
    {
        int track = Branch(at + 5);
        if (!Matches(track, ProDosTrack)) { return null; }
        int sector = Branch(track + 6);
        return Matches(sector, ProDosSector) ? Peek(Word(sector + 4)) : null;
    }

    // The sector that the Apple III's ROM or SOS compares the field's with, soon after the call for the field.
    private byte? WantedAfter(int caller)
    {
        for (int at = caller; at < caller + RomLookup; at++)
        {
            if (Matches(at, RomWanted)) { return Peek(Peek(at + 3)); }
            if (Matches(at, SosWanted)) { return Peek(Peek(at + 1)); }
        }

        return null;
    }

    // Turns the disk to a sector. If the program looks for the same one again so soon, it may not have found it, and then
    // it looks in its own time, as it would.
    private bool Seek(byte sector)
    {
        if (Turning() is not { } drive) { return false; }
        (IDevice, double, byte) sought = (drive, drive.Head.Track, sector);
        ulong now = host.Ticks;
        if (_sought == sought && now < _soughtUntil) { return false; }
        _sought = sought;
        _soughtUntil = now + (ulong)(host.Hertz / 4);
        return drive switch
        {
            Apple2FloppyDrive card => card.TurnTo(sector),
            DiskPort525Drive port => port.TurnTo(sector),
            _ => false
        };
    }

    // Leaves one turn of a delay that counts A down, and adds those left out to a count, if it keeps one.
    private bool Wait(int countLow = -1, int countHigh = -1, byte last = 1)
    {
        byte turns = host.Accumulator;
        if (turns == last || Turning() is null) { return false; }
        if (countLow >= 0)
        {
            int count = Peek(countLow) + (Peek(countHigh) << 8) + (byte)(turns - 1);
            Write(countLow, (byte)count);
            Write(countHigh, (byte)(count >> 8));
        }

        host.Accumulator = last;
        return true;
    }

    // Leaves one turn of a loop that waits for a count to come to 0.
    private bool FinishCount(int countLow, int countHigh)
    {
        if ((Peek(countLow) & Peek(countHigh)) == 0xFF || Turning() is null) { return false; }
        Write(countLow, 0xFF);
        Write(countHigh, 0xFF);
        return true;
    }

    // The 5.25-inch drive that turns, if just one does.
    private IDiskDrive? Turning()
    {
        IDiskDrive? turning = null;
        IReadOnlyList<IDevice> devices = host.Devices;
        for (int i = 0; i < devices.Count; i++)
        {
            if (!Turns(devices[i])) { continue; }
            if (turning is not null) { return null; }
            turning = (IDiskDrive)devices[i];
        }

        return turning;
    }

    private static bool Turns(IDevice device) =>
        device is Apple2FloppyDrive or DiskPort525Drive && device.Activity != DeviceActivity.Idle;

    // The address after the JSR that came here.
    private int Caller()
    {
        byte stack = host.StackPointer;
        return Peek(StackPage + (byte)(stack + 1)) + (Peek(StackPage + (byte)(stack + 2)) << 8) + 1;
    }

    private int Branch(int at) => at + 2 + (sbyte)Peek(at + 1);

    private bool Matches(int at, ReadOnlySpan<short> code)
    {
        for (int i = 0; i < code.Length; i++)
        {
            if (code[i] != Any && Peek(at + i) != code[i]) { return false; }
        }

        return true;
    }

    private byte Peek(int address) => host.Peek((ushort)address);

    private int Word(int address) => Peek(address) | (Peek(address + 1) << 8);

    private void Write(int address, byte value) => host.Write((ushort)address, value);
}
