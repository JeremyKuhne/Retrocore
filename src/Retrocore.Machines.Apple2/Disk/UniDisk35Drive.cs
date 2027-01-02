// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A UniDisk 3.5: a drive for 400K and 800K disks with a controller of its own, a 65C02, that answers SmartPort's calls
///  over the disk port's lines (<see cref="SmartPortBus"/>).
/// </summary>
/// <remarks>
///  <para>
///   The calls and their errors are SmartPort's [1 ch. 8]. The drive has no device control block, does not answer
///   Control's reset, and has no extended calls. Its status and information are as the manual gives them for a type $01,
///   subtype $00 device, but the name, and the version of 0, are this drive's own, as no document has them.
///  </para>
///  <para>
///   Not modeled: the 65C02 and its program, so Control's calls that load and run a routine there, $05 to $07, are
///   refused with the error for a control code that a device does not have. The tags of Macintosh disks' 524-byte blocks
///   read as zeros and are not kept.
///  </para>
///  <para>
///   How long the drive takes is an estimate, from the disk's turning and the head's steps: Apple's documents give no times.
///  </para>
///  <para>
///   Reference: [1] <em>Apple IIc Technical Reference Manual</em>, second edition (Apple, 1989).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class UniDisk35Drive : Apple2Disk35Drive
{
    /// <summary>
    ///  SmartPort's error for no disk.
    /// </summary>
    internal const byte Offline = 0x2F;

    private const byte NoError = 0;
    private const byte BadCommand = 0x01;
    private const byte BadControl = 0x21;
    private const byte BadControlParameter = 0x22;
    private const byte NoWrite = 0x2B;
    private const byte BadBlock = 0x2D;

    private const int Extended = 0x40;
    private const int StatusCommand = 0;
    private const int ReadBlockCommand = 1;
    private const int WriteBlockCommand = 2;
    private const int FormatCommand = 3;
    private const int ControlCommand = 4;
    private const int ReadCommand = 8;
    private const int WriteCommand = 9;

    // Where a command packet has a call's own parameters, after the command, their count and the buffer's address.
    private const int Parameters = 4;

    private const int BlockSize = 512;
    private const int TagSize = 12;

    // A device of blocks that reads, writes and formats, and then a disk and its protection.
    private const byte IsBlockDevice = 0xE8;
    private const byte HasDisk = 0x10;
    private const byte IsProtected = 0x04;

    // The port's clocks in a second, and the time of a sector, a twelfth of the outer tracks' turn at 394 a minute.
    private const uint ClocksPerSecond = 7_159_090;
    private const uint SectorClocks = ClocksPerSecond * 60 / 394 / 12;

    // The next block is a few sectors on. Any other is half a turn away, after the head's steps and its settling.
    private const uint NextClocks = 2 * SectorClocks;
    private const uint LatencyClocks = 5 * SectorClocks;
    private const uint StepClocks = ClocksPerSecond * 12 / 1000;
    private const uint SettleClocks = ClocksPerSecond * 30 / 1000;
    private const uint StartClocks = ClocksPerSecond / 2;
    private const uint MotorClocks = 2 * ClocksPerSecond;
    private const uint AnswerClocks = ClocksPerSecond / 1000;

    private readonly Func<ulong> _now;
    [NotState("The disk, which the state keeps itself")]
    private Disk35Disk? _disk;
    private uint? _lastBlock;
    private bool _lastWrite;

    // When the last block, or format, is done.
    private ulong _doneAt;

    /// <summary>
    ///  Creates the drive.
    /// </summary>
    /// <param name="drive">Its place in the chain, from one.</param>
    /// <param name="now">Gives the time in the port's clocks.</param>
    internal UniDisk35Drive(int drive, Func<ulong> now) : base(
        drive,
        $"unidisk{drive}",
        new DeviceInfo
        {
            Name = $"UniDisk 3.5 {drive}",
            Description = "UniDisk 3.5: 400K and 800K disks",
            FloppySize = FloppySize.Inch35,
            Controller = "Disk port, slot 5",
            Formats = [.. Disk35Disk.Extensions],
            SaveFormats = ["po", "2mg", "hdv", "img"],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
            Tracks = 80,
            Sides = 2
        }) => _now = now;

    /// <summary>
    ///  Gets or sets the unit that the computer gave the drive, or 0 for none since the bus's reset.
    /// </summary>
    internal int Unit { get; set; }

    /// <inheritdoc/>
    private protected override int Slot => 5;

    /// <inheritdoc/>
    private protected override string ShortName => $"UniDisk {Drive}";

    /// <inheritdoc/>
    public override Disk35Disk? Disk => _disk;

    /// <inheritdoc/>
    public override DeviceActivity Activity => !IsTurning
        ? DeviceActivity.Idle
        : _lastWrite ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public override DiskHead Head
    {
        get
        {
            bool isTurning = IsTurning;
            if (_lastBlock is not { } block || _disk is not { } disk)
            {
                return new(isTurning, isTurning, Track: 0, Side: 0, Sector: null);
            }

            (int track, int side, int sector) = disk.Locate(block);
            return new(isTurning, isTurning, track, side, sector);
        }
    }

    private bool IsTurning => _lastBlock is not null && _disk is not null && _now() < _doneAt + MotorClocks;

    /// <summary>
    ///  Finds whether a command is followed by a packet of data from the computer.
    /// </summary>
    /// <param name="command">SmartPort's command.</param>
    /// <remarks>
    ///  <para>
    ///   The computer sends the data before it hears that the drive doesn't know the command: an extended one, with bit 6,
    ///   or one of the two others that send data by the IIgs's ROM 03.
    ///  </para>
    /// </remarks>
    /// <returns>Whether it is.</returns>
    internal static bool TakesData(byte command) =>
        (command & ~Extended) is WriteBlockCommand or ControlCommand or WriteCommand or 0x0A or 0x0C;

    /// <summary>
    ///  Does a call.
    /// </summary>
    /// <param name="command">
    ///  The command packet: the command, the count of its parameters, and seven bytes of them from the buffer's address.
    /// </param>
    /// <param name="data">What the computer sent with it, if it does.</param>
    /// <returns>SmartPort's error or 0, what the computer gets, and the clocks that it takes.</returns>
    internal (byte Error, byte[] Contents, ulong Clocks) Call(ReadOnlySpan<byte> command, ReadOnlySpan<byte> data) => command[0] switch
    {
        StatusCommand => Status(command[Parameters]),
        ReadBlockCommand => Read(BlockAt(command[Parameters..]), tags: 0),
        WriteBlockCommand => Write(BlockAt(command[Parameters..]), data, tags: 0),
        FormatCommand => Format(),
        ControlCommand => Control(command[Parameters]),
        ReadCommand or WriteCommand when CountAt(command) != TagSize + BlockSize => Refused(BadControlParameter),
        ReadCommand => Read(BlockAt(command[(Parameters + 2)..]), TagSize),
        WriteCommand => Write(BlockAt(command[(Parameters + 2)..]), data, TagSize),
        _ => Refused(BadCommand)
    };

    private static uint BlockAt(ReadOnlySpan<byte> bytes) => (uint)(bytes[0] | (bytes[1] << 8) | (bytes[2] << 16));

    private static int CountAt(ReadOnlySpan<byte> command) => command[Parameters] | (command[Parameters + 1] << 8);

    private static (byte Error, byte[] Contents, ulong Clocks) Refused(byte error) => (error, [], AnswerClocks);

    private (byte Error, byte[] Contents, ulong Clocks) Status(byte code)
    {
        byte status = _disk is null ? IsBlockDevice : (byte)(IsBlockDevice | HasDisk | (_disk.IsReadOnly ? IsProtected : 0));
        uint blocks = _disk?.BlockCount ?? 0;
        byte[] general = [status, (byte)blocks, (byte)(blocks >> 8), (byte)(blocks >> 16)];
        return code switch
        {
            0 => (NoError, general, AnswerClocks),
            3 => (NoError, [.. general, 8, .. "DISK 3.5        "u8, 0x01, 0x00, 0x00, 0x00], AnswerClocks),

            // UniDiskStat: 0, the last call's soft error and tries, a routine's A, X and P, and $FF. There are none of these
            // here. (The IIgs Firmware Reference has another 0 before A instead of the $FF.)
            5 => (NoError, [0, 0, 0, 0, 0, 0, 0xFF], AnswerClocks),
            _ => Refused(BadControl)
        };
    }

    private (byte Error, byte[] Contents, ulong Clocks) Control(byte code)
    {
        const byte Eject = 4;
        if (code != Eject) { return Refused(BadControl); }
        if (_disk is { } disk)
        {
            Unload();
            KeepEjected(disk);
        }

        return (NoError, [], ClocksPerSecond / 2);
    }

    private (byte Error, byte[] Contents, ulong Clocks) Read(uint block, int tags)
    {
        if (_disk is not { } disk) { return Refused(Offline); }
        if (block >= disk.BlockCount) { return Refused(BadBlock); }
        ulong clocks = Move(disk, block, write: false);
        byte[] contents = new byte[tags + BlockSize];
        disk.ReadBlock(block, contents.AsSpan(tags));
        return (NoError, contents, clocks);
    }

    private (byte Error, byte[] Contents, ulong Clocks) Write(uint block, ReadOnlySpan<byte> data, int tags)
    {
        if (_disk is not { } disk) { return Refused(Offline); }
        if (disk.IsReadOnly) { return Refused(NoWrite); }
        if (block >= disk.BlockCount) { return Refused(BadBlock); }
        if (data.Length != tags + BlockSize) { return Refused(BadControlParameter); }
        ulong clocks = Move(disk, block, write: true);
        disk.WriteBlock(block, data[tags..]);
        return (NoError, [], clocks);
    }

    // Each side of each track takes a turn to write and another to check, about ten sectors each.
    private (byte Error, byte[] Contents, ulong Clocks) Format()
    {
        if (_disk is not { } disk) { return Refused(Offline); }
        if (disk.IsReadOnly) { return Refused(NoWrite); }
        ulong clocks = Move(disk, disk.BlockCount - 1, write: true) + ((ulong)disk.BlockCount * 2 * SectorClocks);
        _doneAt = _now() + clocks;
        disk.Erase();
        return (NoError, [], clocks);
    }

    // Takes the head to a block, and gives the clocks until it has gone by.
    private ulong Move(Disk35Disk disk, uint block, bool write)
    {
        ulong clocks = IsTurning ? 0 : StartClocks;
        int track = disk.Locate(block).Track;
        int steps = Math.Abs(track - (_lastBlock is { } last ? disk.Locate(last).Track : 0));
        clocks += steps != 0 ? ((ulong)steps * StepClocks) + SettleClocks : 0;
        clocks += steps == 0 && block == _lastBlock + 1 ? NextClocks : LatencyClocks;
        _lastBlock = block;
        _lastWrite = write;
        _doneAt = _now() + clocks;
        return clocks;
    }

    /// <inheritdoc/>
    private protected override void Load(Disk35Disk disk)
    {
        if (disk.IsMfm)
        {
            throw new ArgumentException($"{Info.Name} takes 400K and 800K disks, not a PC's 720K or 1440K ones.", nameof(disk));
        }

        _disk = disk;
        _lastBlock = null;
    }

    /// <inheritdoc/>
    private protected override void Unload()
    {
        _disk = null;
        _lastBlock = null;
    }
}
