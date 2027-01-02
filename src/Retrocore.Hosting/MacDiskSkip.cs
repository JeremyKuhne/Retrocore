// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Hosting;

/// <summary>
///  Shortens a Macintosh's floppy disk transfers: the ROM's disk driver waits no longer than it takes to go on, finds
///  each sector's address at once, and has the sector as soon as it starts to read it.
/// </summary>
/// <param name="target">The machine.</param>
/// <remarks>
///  <para>
///   The driver (<c>PlusRom.SonyDriver.asm</c>, and the same in the 64 KB ROMs, <c>Rom64K.SonyDriver.asm</c>) waits by
///   a timer, for the heads, the motor and the time between two sectors. This has the timer run for its shortest time,
///   a millisecond, and the drive ready, a 400K one's motor at the speed that the driver has set. Then it turns the
///   disk to just before the next address as the driver starts to look for one (<c>FindAddress</c>), except right
///   after a write, and gives it the sector as it starts to read its data (<c>ReadSectorData</c>). The SE FDHD's and
///   the Classic's ROM has others of these two for 720K and 1.4 MB disks (<c>SeRom.MfmSectors.asm</c>).
///  </para>
///  <para>
///   A sector with an error, a comparison and a write are left to the driver, but for its waits. The code is known by
///   its instructions, wherever it is, as a System file or a program can put other routines in the driver's vectors.
///   One that reads a disk in its own way runs as in Fast.
///  </para>
/// </remarks>
internal sealed class MacDiskSkip(MacDebugTarget target) : IDiskSkip
{
    // The driver's variables in low memory.
    private const int DiskResume = 0x0124;
    private const int ComparingRead = 0x012C;
    private const int DiskSector = 0x02FA;
    private const int Tags = 0x02FC;
    private const int MfmCrc = Tags + 8;
    private const int TagSize = 12;
    private const int SectorSize = 512;

    // ReadSectorData's DATA_MARK_BYTES.
    private const int MarkLimit = 48;

    // The SWIM's handshake with the last byte of a CRC that was right: a byte is there, and the motor is on.
    private const byte LastHandshake = 0x90;

    // The timer's shortest time, in the driver's tenths of a millisecond.
    private const ushort ShortestWait = 10;

    // A run of transfers ends this long after the last, a little after the driver has stopped the motor: that is after
    // 2.5 seconds (DiskVariable::MOTOR_ON_TIME).
    private const int RunSeconds = 3;

    // The 68000's flags that a test sets, and the one for 0.
    private const int TestFlags = 0x0F;
    private const int Zero = 0x04;

    private readonly MacintoshMachine _machine = target.Machine;
    private IDevice? _shortened;
    private ulong _shortenedUntil;
    private ulong _idleAt;

    // StartDiskTimer, once it has taken the time off what the motor still needs: CMPI.W #TENTHS,D0, BCC.S LongEnough,
    // MOVEQ #TENTHS,D0, DIVU #TENTHS,D0.
    private static ReadOnlySpan<byte> TimerWait => [0x0C, 0x40, 0x00, 0x0A, 0x64, 0x02, 0x70, 0x0A, 0x80, 0xFC, 0x00, 0x0A];

    // The 64 KB ROMs' WaitWithTimer, there: MOVEQ #TENTH_COUNTS,D1, MULU D0,D1, BCLR #5,Via::AUXILIARY_CONTROL(A2).
    private static ReadOnlySpan<byte> OldTimerWait => [0x72, 0x4E, 0xC2, 0xC0, 0x08, 0xAA, 0x00, 0x05, 0x16, 0x00];

    // FindAddress, with the blank disk's count in D2: MOVE.L (A7)+,DiskResume, TST.B (A5), BMI.S CheckByte,
    // MOVE.B (A6),-(A7), MOVE.B (A4),D5, DBF D2,CountByte.
    private static ReadOnlySpan<byte> AddressSearch =>
        [0x21, 0xDF, 0x01, 0x24, 0x4A, 0x15, 0x6B, 0x02, 0x1F, 0x16, 0x1A, 0x14, 0x51, 0xCA, 0x00, 0x08];

    // ReadSectorData: MOVE.L (A7)+,DiskResume, MOVEQ #DATA_MARK_BYTES,D2, MOVEQ #0,D3, MOVEQ #$FFFFFFC0,D0, and the
    // counts of bytes to D4.
    private static ReadOnlySpan<byte> SectorRead =>
        [0x21, 0xDF, 0x01, 0x24, 0x74, 0x30, 0x76, 0x00, 0x70, 0xC0, 0x28, 0x3C, 0x01, 0xFE, 0x00, 0x0A];

    // The SE FDHD's and Classic's FindMfmAddress::Find: MOVE.L (A7)+,DiskResume, LEA BufTgFNum,A0, CLR.L (A0)+ three
    // times.
    private static ReadOnlySpan<byte> MfmAddressSearch =>
        [0x21, 0xDF, 0x01, 0x24, 0x41, 0xF8, 0x02, 0xFC, 0x42, 0x98, 0x42, 0x98, 0x42, 0x98];

    // ReadMfmSector::Read: MOVE.L (A7)+,DiskResume, MOVE.W #DISK_BLOCK_BYTES - 1,D4, TST.B
    // Ism::READ_ERROR - Ism::READ_MARK(A4).
    private static ReadOnlySpan<byte> MfmSectorRead => [0x21, 0xDF, 0x01, 0x24, 0x38, 0x3C, 0x01, 0xFF, 0x4A, 0x2C, 0x02, 0x00];

    // The marks that A1 points to then, before a sector's data and after it, and in MFM those before it.
    private static ReadOnlySpan<byte> DataMarks => [0xD5, 0xAA, 0xAD, 0xDE, 0xAA];

    private static ReadOnlySpan<byte> MfmDataMarks => [0xA1, 0xA1, 0xA1, 0xFB];

    /// <inheritdoc/>
    public bool MaySkip
    {
        get
        {
            if (Turning() is not null) { return true; }
            _idleAt = target.MachineTicks;
            return false;
        }
    }

    /// <inheritdoc/>
    public bool TryComplete(out IDevice? device)
    {
        device = null;
        if (!target.IsInstructionBoundary || _machine.Processor.IsStopped || _machine.Processor.IsHalted)
        {
            return false;
        }

        uint at = target.ProgramCounter;
        bool isRead = false;
        MacFloppyDrive? drive;
        switch (_machine.Peek(at))
        {
            case 0x0C when Matches(at, TimerWait):
            case 0x72 when Matches(at, OldTimerWait):
                drive = ShortenWait();
                break;
            case 0x21 when Matches(at, AddressSearch):
                drive = TurnToAddress(isMfm: false);
                break;
            case 0x21 when Matches(at, MfmAddressSearch):
                drive = TurnToAddress(isMfm: true);
                break;
            case 0x21 when Matches(at, SectorRead):
                drive = ReadSector(isMfm: false);
                isRead = drive is not null;
                break;
            case 0x21 when Matches(at, MfmSectorRead):
                drive = ReadSector(isMfm: true);
                isRead = drive is not null;
                break;
            default:
                return false;
        }

        if (drive is null) { return false; }

        // One report does for a run of transfers: until the drive has had time to stop.
        ulong now = target.MachineTicks;
        if (!ReferenceEquals(_shortened, drive) || now >= _shortenedUntil) { device = drive; }
        _shortened = drive;
        _shortenedUntil = now + (ulong)(target.MachineHertz * RunSeconds);
        return isRead;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A host that runs in batches looks at each instruction only from the batch after the motor starts.
    ///  </para>
    /// </remarks>
    public bool IsPending(IDevice device) =>
        (ReferenceEquals(_shortened, device) && target.MachineTicks < _shortenedUntil)
            || (ReferenceEquals(Turning(), device) && target.MachineTicks - _idleAt < (ulong)(target.MachineHertz / 10));

    private MacFloppyDrive? ShortenWait()
    {
        if (Turning() is not { } drive) { return null; }
        _machine.Bus.Video.SettleDiskSpeed();
        _machine.Bus.Drives.SetSpeed(_machine.Bus.Video.DiskSpeed.Speed);
        _machine.Bus.Drives.Run();
        drive.Drive.Settle();
        M68000Registers registers = _machine.Processor.Registers;
        if ((ushort)registers.D0 > ShortestWait)
        {
            registers.D0 = (registers.D0 & 0xFFFF0000) | ShortestWait;
            _machine.Processor.Registers = registers;
        }

        return drive;
    }

    private MacFloppyDrive? TurnToAddress(bool isMfm)
    {
        if (Turning() is not { } drive) { return null; }
        _machine.Bus.Drives.Run();
        return drive.Drive.TurnToAddress(isMfm) ? drive : null;
    }

    // What ReadSectorData or ReadMfmSector::Read does, up to its return.
    private MacFloppyDrive? ReadSector(bool isMfm)
    {
        M68000Registers registers = _machine.Processor.Registers;
        Span<byte> ram = _machine.Bus.Ram;
        uint stack = registers.SupervisorStackPointer;
        if (Turning() is not { } drive
            || _machine.Peek(ComparingRead) != 0
            || registers.A7 != stack
            || stack + 4 > ram.Length
            || registers.A0 < Tags + TagSize
            || registers.A0 > ram.Length - SectorSize
            || !Matches(registers.A1, isMfm ? MfmDataMarks : DataMarks))
        {
            return null;
        }

        _machine.Bus.Drives.Run();
        Span<byte> data = ram.Slice((int)registers.A0, SectorSize);
        if (isMfm)
        {
            // The mark, the data and the CRC. The driver keeps the CRC and what the chip said of the last byte.
            Span<byte> field = stackalloc byte[1 + SectorSize + 2];
            if (!drive.Drive.TryReadMfm(field)) { return null; }
            field.Slice(1, SectorSize).CopyTo(data);
            field[^2..].CopyTo(ram[MfmCrc..]);
            ram[MfmCrc + 2] = 0;
            ram[MfmCrc + 3] = LastHandshake;
        }
        else
        {
            // The sector's number, the tags and the data.
            Span<byte> field = stackalloc byte[1 + TagSize + SectorSize];
            if (!drive.Drive.TryReadGcr(MarkLimit, field)) { return null; }
            field[..(1 + TagSize)].CopyTo(ram[(DiskSector + 1)..]);
            field[(1 + TagSize)..].CopyTo(data);
        }

        ram.Slice((int)stack, 4).CopyTo(ram[DiskResume..]);

        // D0 is the result, and the flags are of a test of it. The driver counts on no other register but A3 to A6, and
        // in MFM also D3, D6 and D7.
        registers.D0 = 0;
        registers.A0 += SectorSize;
        registers.StatusRegister = (ushort)((registers.StatusRegister & ~TestFlags) | Zero);
        registers.ProgramCounter = BinaryPrimitives.ReadUInt32BigEndian(ram[(int)stack..]);
        registers.SupervisorStackPointer = stack + 4;
        _machine.Processor.Registers = registers;
        return drive;
    }

    // The drive whose motor runs: the computer enables only one at a time.
    private MacFloppyDrive? Turning()
    {
        IReadOnlyList<IDevice> devices = target.Devices.Installed;
        for (int i = 0; i < devices.Count; i++)
        {
            if (devices[i] is MacFloppyDrive drive && drive.Activity != DeviceActivity.Idle) { return drive; }
        }

        return null;
    }

    private bool Matches(uint at, ReadOnlySpan<byte> code)
    {
        for (int i = 0; i < code.Length; i++)
        {
            if (_machine.Peek((at + (uint)i) & 0xFFFFFF) != code[i]) { return false; }
        }

        return true;
    }
}
