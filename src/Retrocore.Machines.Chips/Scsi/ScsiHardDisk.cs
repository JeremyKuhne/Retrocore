// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  A SCSI hard disk of 512-byte blocks, with the commands of Seagate's ST225N.
/// </summary>
/// <remarks>
///  <para>
///   The commands are the drive's own [1, table 13] but for its usage counters, defect lists and diagnostic results:
///   Test Unit Ready, Rezero Unit, Request Sense, Format Unit, Reassign Blocks, Read, Write, Seek, Inquiry, Mode
///   Select, Reserve, Release, Mode Sense, Start/Stop, Send Diagnostic, Read Capacity, and Read and Write with ten
///   bytes. Its size is its blocks', and Mode Sense gives them the drive's 4 heads and 17 sectors a track, with as many
///   cylinders as they fill. Mode Select's parameters are taken and change nothing, unlike the drive's, so Mode Sense
///   gives no changeable value; and a block length other than 512 is refused. The manual's table of its page codes
///   prints 3DH for both the default and the changeable values [1, table 40]; the latter are taken to be 3EH, between
///   it and the current values' 3FH. Lists of defects are taken and not looked at, as an image has no defects, so the
///   blocks that Reassign Blocks lists keep their data, which the drive loses [1, section 4.5]. Formatting makes every
///   block 0: the manual doesn't say what the drive writes. A relative address, which the drive doesn't support [1,
///   section 3.8.2.4], is refused.
///  </para>
///  <para>
///   The Inquiry data ends before the drive's list of commands and serial number, and its three revisions, whose
///   values the manual leaves out, are the character 0. Nor does it say where in their fields the vendor's and the
///   drive's names are: they are at the end, where the table of drives in Apple's HD SC Setup 2.0.3 has them. The drive
///   answers the first command after a reset with Unit Attention, and this one doesn't: the Macintosh Plus can't start
///   from a disk that does [2, page 4]. A write to a protected disk has the standard's Data Protect sense key [3, table
///   7-6], which the drive has no use for.
///  </para>
///  <para>
///   References: [1] <em>ST225N Product Manual</em>, 36015-001 revision H (Seagate, February 1986); [2] <em>SCSI
///   Development Package</em>, version 1.0 (Apple, 1986); [3] ANSI X3.131-1986.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class ScsiHardDisk : ScsiTarget
{
    private const int BlockSize = 512;
    private const int Heads = 4;
    private const int SectorsPerTrack = 17;

    // The sense keys.
    private const byte NoSense = 0x0;
    private const byte NotReady = 0x2;
    private const byte IllegalRequest = 0x5;
    private const byte DataProtect = 0x7;

    // The error codes.
    private const byte DriveNotReady = 0x04;
    private const byte InvalidCommand = 0x20;
    private const byte InvalidParameter = 0x24;
    private const byte InvalidUnit = 0x25;

    // The mode pages.
    private const byte OperatingPage = 0x00;
    private const byte RecoveryPage = 0x01;
    private const byte DisconnectionPage = 0x02;
    private const byte FormatPage = 0x03;
    private const byte GeometryPage = 0x04;
    private const byte DefaultPages = 0x3D;
    private const byte ChangeablePages = 0x3E;

    private const byte LogicalUnitMissing = 0x7F;

    private static readonly byte[] s_vendor = [.. " SEAGATE"u8];
    private static readonly byte[] s_product = [.. "          ST225N"u8];

    private uint _block;
    private int _blocks;
    private int _moreData;
    private byte _senseKey;
    private byte _senseCode;
    private uint? _senseBlock;

    /// <summary>
    ///  Creates a disk.
    /// </summary>
    /// <param name="id">Its SCSI ID, 0-7.</param>
    /// <param name="blocks">Its blocks, or null for one that isn't there: it doesn't answer.</param>
    public ScsiHardDisk(int id, IBlockDevice? blocks = null)
        : base(id)
    {
        Blocks = blocks;
    }

    /// <summary>
    ///  Gets or sets the blocks, or null for a disk that isn't there.
    /// </summary>
    [NotState("The disk, which the state keeps itself")]
    public IBlockDevice? Blocks { get; set; }

    /// <summary>
    ///  Gets what is told of each block that a read or write command moves, and whether it writes it, or null.
    /// </summary>
    [NotState("Set as the machine is built")]
    public Action<uint, bool>? BlockMoved { get; init; }

    /// <inheritdoc/>
    protected override bool IsReady => Blocks is not null;

    /// <inheritdoc/>
    protected override void Reset()
    {
        _moreData = 0;
        ClearSense();
    }

    /// <inheritdoc/>
    protected override ScsiTransfer Execute(ReadOnlySpan<byte> command)
    {
        const byte RequestSense = 0x03;
        const byte Inquiry = 0x12;

        _moreData = 0;
        byte operation = command[0];
        if (operation == RequestSense) { return SendSense(command[4]); }
        ClearSense();

        // An Inquiry finds that a unit isn't there; no other command does anything with it.
        if (LogicalUnit != 0 && operation != Inquiry) { return Fail(IllegalRequest, InvalidUnit); }
        if (Blocks is null && operation != Inquiry) { return Fail(NotReady, DriveNotReady); }
        switch (operation)
        {
            // Test Unit Ready, Rezero Unit, Release and Start/Stop.
            case 0x00 or 0x01 or 0x17 or 0x1B:
                return ScsiTransfer.None;

            // Reserve, which keeps out no one where there is one initiator, and has a list only of extents; and a
            // diagnostic that finds nothing wrong. Their parameters are taken and not looked at.
            case 0x16 when (command[1] & 0x01) == 0:
                return ScsiTransfer.None;
            case 0x16 or 0x1D:
                return Take(BinaryPrimitives.ReadUInt16BigEndian(command[3..]));
            case 0x04:
                return Format(hasDefects: (command[1] & 0x10) != 0);
            case 0x07:
                return TakeCounted();
            case 0x08 or 0x0A:
                int count = command[4] == 0 ? 256 : command[4];
                return Transfer(ShortAddress(command), count, isWrite: operation == 0x0A);
            case 0x25 or 0x28 or 0x2A when (command[1] & 0x01) != 0:
                return Fail(IllegalRequest, InvalidParameter);
            case 0x28 or 0x2A:
                uint address = BinaryPrimitives.ReadUInt32BigEndian(command[2..]);
                count = BinaryPrimitives.ReadUInt16BigEndian(command[7..]);
                return Transfer(address, count, isWrite: operation == 0x2A);
            case 0x0B:
                uint block = ShortAddress(command);
                return block < BlockCount ? ScsiTransfer.None : Fail(IllegalRequest, InvalidParameter, block);
            case Inquiry:
                return Send(command[4], Identify());
            case 0x15:
                return Take(command[4]);
            case 0x1A:
                return Send(command[4], ModeSense((byte)(command[2] & 0x3F)));
            case 0x25:
                return SendCapacity(command);
            default:
                return Fail(IllegalRequest, InvalidCommand);
        }
    }

    /// <inheritdoc/>
    protected override ScsiTransfer Continue(ReadOnlySpan<byte> command)
    {
        switch (command[0])
        {
            case 0x08 or 0x28:
                _block++;
                _blocks--;
                return NextRead();
            case 0x0A or 0x2A:
                if (_block >= BlockCount) { return Fail(NotReady, DriveNotReady, _block); }
                if (IsProtected) { return Fail(DataProtect, InvalidParameter, _block); }
                Blocks?.WriteBlock(_block, Buffer);
                BlockMoved?.Invoke(_block, arg2: true);
                _block++;
                return --_blocks > 0 ? ScsiTransfer.Out : ScsiTransfer.None;
            case 0x04 or 0x07 when _moreData < 0:
                // The defect list's header, whose last two bytes are the length of the rest.
                ScsiTransfer rest = Take(BinaryPrimitives.ReadUInt16BigEndian(Buffer.AsSpan(2)));
                return rest != ScsiTransfer.None || command[0] != 0x04 ? rest : Erase();
            case 0x04 when _moreData == 0:
                return Erase();
            case 0x15:
                // The header's last byte is the block descriptor's length, whose last three are the block's.
                if (Length < 12 || Buffer[3] < 8) { return ScsiTransfer.None; }
                int length = (Buffer[9] << 16) | BinaryPrimitives.ReadUInt16BigEndian(Buffer.AsSpan(10));
                return length is 0 or BlockSize ? ScsiTransfer.None : Fail(IllegalRequest, InvalidParameter);
            default:
                return _moreData > 0 ? Take(_moreData) : ScsiTransfer.None;
        }
    }

    private uint BlockCount => Blocks?.BlockCount ?? 0;

    // A host can protect the disk or change it for another at any time, a command's middle included.
    private bool IsProtected => Blocks?.IsReadOnly == true;

    // The 21-bit address of a six-byte command.
    private static uint ShortAddress(ReadOnlySpan<byte> command) =>
        BinaryPrimitives.ReadUInt32BigEndian(command) & 0x1F_FFFF;

    private ScsiTransfer Transfer(uint block, int count, bool isWrite)
    {
        uint size = BlockCount;
        if (block >= size || (uint)count > size - block)
        {
            // The sense gives the first address that is past the end.
            return Fail(IllegalRequest, InvalidParameter, Math.Max(block, size));
        }

        if (isWrite && IsProtected) { return Fail(DataProtect, InvalidParameter, block); }
        _block = block;
        _blocks = count;
        if (!isWrite) { return NextRead(); }
        Length = BlockSize;
        return count != 0 ? ScsiTransfer.Out : ScsiTransfer.None;
    }

    private ScsiTransfer NextRead()
    {
        if (_blocks == 0) { return ScsiTransfer.None; }
        if (_block >= BlockCount) { return Fail(NotReady, DriveNotReady, _block); }
        Blocks?.ReadBlock(_block, Buffer);
        BlockMoved?.Invoke(_block, arg2: false);
        Length = BlockSize;
        return ScsiTransfer.In;
    }

    private ScsiTransfer Send(int allocation, ReadOnlySpan<byte> data)
    {
        Length = Math.Min(allocation, data.Length);
        data[..Length].CopyTo(Buffer);
        return Length != 0 ? ScsiTransfer.In : ScsiTransfer.None;
    }

    // Takes parameters, in as many buffers as they fill.
    private ScsiTransfer Take(int count)
    {
        Length = Math.Min(count, Buffer.Length);
        _moreData = count - Length;
        return Length != 0 ? ScsiTransfer.Out : ScsiTransfer.None;
    }

    // Takes a list of defects, whose header has its length.
    private ScsiTransfer TakeCounted()
    {
        Length = 4;
        _moreData = -1;
        return ScsiTransfer.Out;
    }

    private ScsiTransfer Format(bool hasDefects)
    {
        if (IsProtected) { return Fail(DataProtect, InvalidParameter); }
        return hasDefects ? TakeCounted() : Erase();
    }

    private ScsiTransfer Erase()
    {
        if (Blocks is null) { return Fail(NotReady, DriveNotReady); }
        if (IsProtected) { return Fail(DataProtect, InvalidParameter); }
        Array.Clear(Buffer);
        for (uint block = 0; block < BlockCount; block++) { Blocks.WriteBlock(block, Buffer); }
        return ScsiTransfer.None;
    }

    private byte[] Identify()
    {
        byte[] data = new byte[36];
        data[0] = LogicalUnit == 0 ? (byte)0 : LogicalUnitMissing;
        data[2] = 1;
        data[4] = (byte)(data.Length - 5);
        s_vendor.CopyTo(data, 8);
        s_product.CopyTo(data, 16);
        data.AsSpan(32, 3).Fill((byte)'0');
        return data;
    }

    private byte[] ModeSense(byte page)
    {
        uint count = BlockCount;
        uint cylinders = (count + (Heads * SectorsPerTrack) - 1) / (Heads * SectorsPerTrack);
        List<byte> data =
        [
            0, 0, IsProtected ? (byte)0x80 : (byte)0, 8,
            0, (byte)(count >> 16), (byte)(count >> 8), (byte)count, 0, 0, BlockSize >> 8, 0
        ];

        for (byte code = OperatingPage; code <= GeometryPage; code++)
        {
            if (page < DefaultPages && page != code) { continue; }

            // Only the operating parameters could change, and here none does.
            if (page == ChangeablePages && code != OperatingPage) { continue; }
            byte[] parameters = new byte[code switch
            {
                OperatingPage => 2,
                RecoveryPage or DisconnectionPage => 0,
                FormatPage => 22,
                _ => 16
            }];

            if (code == FormatPage)
            {
                parameters[9] = SectorsPerTrack;
                BinaryPrimitives.WriteUInt16BigEndian(parameters.AsSpan(10), BlockSize);
                parameters[13] = 1;
            }
            else if (code == GeometryPage)
            {
                parameters[0] = (byte)(cylinders >> 16);
                BinaryPrimitives.WriteUInt16BigEndian(parameters.AsSpan(1), (ushort)cylinders);
                parameters[3] = Heads;
            }

            data.Add(code);
            data.Add((byte)parameters.Length);
            data.AddRange(parameters);
        }

        data[0] = (byte)(data.Count - 1);
        return [.. data];
    }

    private ScsiTransfer SendCapacity(ReadOnlySpan<byte> command)
    {
        Span<byte> data = stackalloc byte[8];
        uint last = BlockCount - 1;
        if ((command[8] & 0x01) != 0)
        {
            // The last block of the cylinder an address is in, before a seek.
            uint address = BinaryPrimitives.ReadUInt32BigEndian(command[2..]);
            if (address > last) { return Fail(IllegalRequest, InvalidParameter, address); }
            const uint Cylinder = Heads * SectorsPerTrack;
            last = Math.Min(last, (address / Cylinder * Cylinder) + Cylinder - 1);
        }

        BinaryPrimitives.WriteUInt32BigEndian(data, last);
        BinaryPrimitives.WriteUInt32BigEndian(data[4..], BlockSize);
        return Send(data.Length, data);
    }

    // Fewer than five bytes asked for are the four of the nonextended sense.
    private ScsiTransfer SendSense(int allocation)
    {
        if (LogicalUnit != 0 && _senseKey == NoSense) { (_senseKey, _senseCode) = (IllegalRequest, InvalidUnit); }
        byte[] data = new byte[allocation < 5 ? 4 : 22];
        uint block = _senseBlock ?? 0;
        if (allocation < 5)
        {
            allocation = 4;
            BinaryPrimitives.WriteUInt32BigEndian(data, block & 0x1F_FFFF);
            data[0] = (byte)((_senseBlock is null ? 0 : 0x80) | _senseCode);
        }
        else
        {
            data[0] = (byte)((_senseBlock is null ? 0 : 0x80) | 0x70);
            data[2] = _senseKey;
            BinaryPrimitives.WriteUInt32BigEndian(data.AsSpan(3), block);
            data[7] = 14;
            data[12] = _senseCode;
            BinaryPrimitives.WriteUInt16BigEndian(data.AsSpan(18), (ushort)(block / (Heads * SectorsPerTrack)));
            data[20] = (byte)(block / SectorsPerTrack % Heads);
            data[21] = (byte)(block % SectorsPerTrack);
        }

        ClearSense();
        return Send(allocation, data);
    }

    private ScsiTransfer Fail(byte key, byte code, uint? block = null)
    {
        (_senseKey, _senseCode, _senseBlock) = (key, code, block);
        Fail();
        return ScsiTransfer.None;
    }

    private void ClearSense() => (_senseKey, _senseCode, _senseBlock) = (NoSense, 0, null);
}
