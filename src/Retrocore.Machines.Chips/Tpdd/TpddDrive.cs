// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Globalization;
using System.Text;
using Retrocore.Media.Tpdd;

namespace Retrocore.Machines.Chips.Tpdd;

/// <summary>
///  A Tandy Portable Disk Drive on a computer's RS-232 line, at the protocol level: it answers what the computer sends
///  from a disk (<see cref="TpddDirectory"/>) or a folder on the host (<see cref="TpddFolder"/>).
/// </summary>
/// <remarks>
///  <para>
///   Tandy's <i>Portable Disk Drive Software Manual</i> (26-3808S) gives the operation mode: each request is <c>ZZ</c>,
///   a block format, a length, up to 128 bytes of data and a checksum (the sum of the format, length and data,
///   inverted), and each return the same without the <c>ZZ</c>. The drive answers a request whose checksum does not
///   match with nothing. Formats <c>$00</c>-<c>$07</c> are the directory reference, open, close, read, write, delete,
///   format and status; <c>$08</c> puts the TPDD into its FDC-emulation mode, whose commands are a letter, its decimal
///   parameters and a carriage return, each answered with eight hex digits (the error, a sector and a length). The
///   TPDD-2 has no FDC-emulation mode; it takes bank 1 with bit 6 of the format, and adds the condition (<c>$0C</c>),
///   rename (<c>$0D</c>), version (<c>$23</c>), its sector buffer's load and commit (<c>$30</c>) and its memory's write
///   (<c>$31</c>) and read (<c>$32</c>), and system information (<c>$33</c>), as the Bitchin100 wiki and bkw777's
///   pdd.sh, which drives real ones, give them. Each drive ignores the other's formats, but for the TPDD-2's answer to
///   <c>$08</c>, a parameter error, by which TS-DOS tells the drives apart (dlplus's <c>req_fdc</c>).
///  </para>
///  <para>
///   The drive answers at once; a real one takes a moment to seek and turn. A read at the end of a file returns no
///   data, and a write is answered, as pdd.sh finds real drives do; a write's data is 1 to 128 bytes. The TPDD-2's
///   directory reference closes with an empty entry, as pdd.sh waits for, and takes its status with bank 1's bit
///   (<c>$47</c>) too, as pdd.sh sends it. A TPDD lists its directory as its firmware does, the files with the asked
///   attribute first and then the rest, and keeps one state for the reference and the listing, which a read, write,
///   close or delete ends; a TPDD-2 lists its bank in directory order, its firmware's order not traced. The TPDD's
///   FDC-emulation mode reaches only a disk: a folder has no sectors, and it reports one unformatted (<c>$A0</c>); a
///   folder is a TPDD's disk, so the TPDD-2's sector buffer never meets one. FDC-emulation mode takes the first command
///   letter in a line's last 32 characters and reads a missing or unreadable number as the manual's default (the sector
///   0, the logical sector 1, F's and G's size code 3, 256 bytes); a negative one is a parameter error (<c>$21</c>), as
///   dlplus answers, but for D, which takes none, and M, which leaves the mode only for M1. F's and G's first number is
///   the size code, not a sector, so a large one is not refused as a sector; where an error's reply carries it, past
///   two hex digits, it replies as <c>$FF</c>. The TPDD-2's memory outside its RAM at <c>$8000</c>-<c>$87FF</c> reads
///   as zero and ignores writes, and an access that straddles that RAM's ends is a parameter error; it runs no program
///   sent to it (<c>$34</c>). Changing the disk keeps the drive's mode and forgets what was referenced and open, and an
///   FDC-emulation command waiting for its data or its carriage return.
///  </para>
/// </remarks>
public sealed partial class TpddDrive
{
    private const byte Sync = (byte)'Z';
    private const byte CarriageReturn = 0x0D;

    // Operation mode's formats.
    private const byte Reference = 0x00;
    private const byte Open = 0x01;
    private const byte Close = 0x02;
    private const byte Read = 0x03;
    private const byte Write = 0x04;
    private const byte Delete = 0x05;
    private const byte FormatDisk = 0x06;
    private const byte Status = 0x07;
    private const byte FdcMode = 0x08;
    private const byte Condition = 0x0C;
    private const byte Rename = 0x0D;
    private const byte Version = 0x23;
    private const byte SectorBuffer = 0x30;
    private const byte MemoryWrite = 0x31;
    private const byte MemoryRead = 0x32;
    private const byte SystemInformation = 0x33;
    private const byte BankBit = 0x40;

    // Returns.
    private const byte ReadReturn = 0x10;
    private const byte ReferenceReturn = 0x11;
    private const byte NormalReturn = 0x12;
    private const byte VersionReturn = 0x14;
    private const byte ConditionReturn = 0x15;
    private const byte BufferReturn = 0x38;
    private const byte MemoryReadReturn = 0x39;
    private const byte SystemInformationReturn = 0x3A;

    // Open modes.
    private const byte OpenWrite = 1;
    private const byte OpenAppend = 2;
    private const byte OpenRead = 3;

    // FDC-emulation mode's errors, as pdd.sh and dlplus find real drives give them.
    private const byte FdcLogicalLow = 0x11;
    private const byte FdcParameter = 0x21;
    private const byte FdcLogicalHigh = 0x12;
    private const byte FdcPhysicalHigh = 0x13;
    private const byte FdcSizeCodeHigh = 0x33;
    private const byte FdcIdNotFound = 0x3C;
    private const byte FdcNotFormatted = 0xA0;
    private const byte FdcWriteProtected = 0xB0;
    private const byte FdcCommand = 0xC1;
    private const byte FdcNoDisk = 0xD1;

    // The TPDD-2's memory: its sector buffer at $8000, the buffer's length, the sector's number, the ID section at
    // $8004, the byte after it at $8010, and the data at $8013.
    private const int RamAddress = 0x8000;
    private const int RamSize = 0x800;
    private const int BufferIdOffset = 0x04;
    private const int BufferExtraOffset = 0x10;
    private const int BufferDataOffset = 0x13;

    private static ReadOnlySpan<byte> VersionData =>
        [0x41, 0x10, 0x01, 0x00, 0x50, 0x05, 0x00, 0x02, 0x00, 0x28, 0x00, 0xE1, 0x00, 0x00, 0x00];

    private static ReadOnlySpan<byte> SystemData => [0x80, 0x13, 0x05, 0x00, 0x10, 0xE1];

    private readonly byte[] _request = new byte[2 + 256];
    private readonly byte[] _reference = new byte[TpddEntry.NameSize];
    private readonly byte[] _ram = new byte[RamSize];
    private readonly StringBuilder _line = new();
    private readonly List<byte> _fdcData = [];

    private TpddModel _model;
    private int _syncs;
    private int _received;
    private bool _fdc;
    private bool _referenced;
    private byte _referenceAttribute;
    private int _referenceBank;
    private readonly int[] _cursor = [-1, -1];

    // The TPDD's listing: whether one is in progress, and whether it is past the files with the asked-for attribute.
    private bool _listing;
    private bool _secondPass;
    private byte _openMode;
    private byte[] _readData = [];
    private int _readOffset;

    // An FDC-emulation command waiting for the computer: its letter, sector, logical sector and the bytes it awaits
    // (1 for a carriage return before data goes out).
    private char _fdcCommand;
    private int _fdcSector;
    private int _fdcLogical;
    private int _fdcAwaiting;

    /// <summary>
    ///  Creates an empty drive.
    /// </summary>
    /// <param name="model">The drive, which a disk put in changes to the disk's.</param>
    public TpddDrive(TpddModel model = TpddModel.Tpdd1) => _model = model;

    /// <summary>
    ///  Gets the drive's model.
    /// </summary>
    public TpddModel Model => _model;

    /// <summary>
    ///  Gets what the drive serves, or null with no disk in it.
    /// </summary>
    public TpddVolume? Volume { get; private set; }

    /// <summary>
    ///  Gets or sets what receives each byte the drive sends to the computer.
    /// </summary>
    public Action<byte>? Output { get; set; }

    /// <summary>
    ///  Gets whether the TPDD is in its FDC-emulation mode.
    /// </summary>
    public bool InFdcMode => _fdc;

    /// <summary>
    ///  Gets the number of requests that read the disk, which counts up as the drive works.
    /// </summary>
    public long Reads { get; private set; }

    /// <summary>
    ///  Gets the number of requests that wrote the disk, which counts up as the drive works.
    /// </summary>
    public long Writes { get; private set; }

    /// <summary>
    ///  Gets or sets what is told of each request that reads (false) or writes (true) the disk, as it does.
    /// </summary>
    public Action<bool>? Accessed { get; set; }

    /// <summary>
    ///  Puts a disk or folder in the drive, which becomes its model's drive; a TPDD-2 has no FDC-emulation mode.
    /// </summary>
    /// <param name="volume">The disk or folder.</param>
    public void Insert(TpddVolume volume)
    {
        ArgumentNullException.ThrowIfNull(volume);
        Eject();
        Volume = volume;
        _model = volume.Model;
        if (_model == TpddModel.Tpdd2) { _fdc = false; }
    }

    /// <summary>
    ///  Takes the disk out, ending any file being written and forgetting what was referenced and open.
    /// </summary>
    /// <returns>What was in the drive, or null.</returns>
    public TpddVolume? Eject()
    {
        TpddVolume? volume = Volume;
        volume?.EndWrite();
        Volume = null;
        Forget();
        return volume;
    }

    /// <summary>
    ///  Returns the drive to operation mode with nothing referenced or open, as turning it off and on does.
    /// </summary>
    public void Reset()
    {
        Volume?.EndWrite();
        Forget();
        _fdc = false;
        Array.Clear(_ram);
    }

    // What a disk change ends: a request or FDC-emulation command half received, the reference, open file and listings.
    private void Forget()
    {
        _syncs = 0;
        _received = 0;
        _line.Clear();
        _fdcData.Clear();
        _fdcAwaiting = 0;
        _referenced = false;
        _cursor[0] = -1;
        _cursor[1] = -1;
        _listing = false;
        _secondPass = false;
        _openMode = 0;
        _readData = [];
        _readOffset = 0;
    }

    /// <summary>
    ///  Takes a byte the computer sends.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Receive(byte value)
    {
        if (_fdc) { ReceiveFdc(value); } else { ReceiveOperation(value); }
    }

    private void ReceiveOperation(byte value)
    {
        // Waiting for the preamble: two or more Z's, then the format.
        if (_received == 0)
        {
            if (value == Sync) { _syncs++; return; }
            if (_syncs < 2) { _syncs = 0; return; }
            _syncs = 0;
        }

        _request[_received++] = value;
        if (_received < 2 || _received < _request[1] + 3) { return; }

        _received = 0;
        int length = _request[1];
        byte sum = 0;
        for (int i = 0; i < length + 2; i++) { sum += _request[i]; }
        if ((byte)~sum != _request[length + 2]) { return; }

        Dispatch(_request[0], _request.AsSpan(2, length));
    }

    private void Dispatch(byte format, ReadOnlySpan<byte> data)
    {
        int bank = 0;
        if (_model == TpddModel.Tpdd2 && (format & BankBit) != 0 && (format & ~BankBit) is <= Delete or Status or Rename)
        {
            bank = 1;
            format &= unchecked((byte)~BankBit);
        }

        switch (format)
        {
            case Reference: DirectoryReference(bank, data); break;
            case Open: OpenFile(bank, data); break;
            case Close: CloseFile(); break;
            case Read: ReadFile(); break;
            case Write: WriteFile(data); break;
            case Delete: DeleteFile(bank); break;
            case FormatDisk: Format(); break;
            case Status: Normal(Volume is null ? TpddError.NoDisk : TpddError.None); break;
            case FdcMode when _model == TpddModel.Tpdd1: EnterFdc(); break;
            case FdcMode: Normal(TpddError.Parameter); break;
            case Condition when _model == TpddModel.Tpdd2: ReportCondition(); break;
            case Rename when _model == TpddModel.Tpdd2: RenameFile(bank, data); break;
            case Version when _model == TpddModel.Tpdd2: Send(VersionReturn, VersionData); break;
            case SectorBuffer when _model == TpddModel.Tpdd2: LoadOrCommit(data); break;
            case MemoryWrite when _model == TpddModel.Tpdd2: WriteMemory(data); break;
            case MemoryRead when _model == TpddModel.Tpdd2: ReadMemory(data); break;
            case SystemInformation when _model == TpddModel.Tpdd2: Send(SystemInformationReturn, SystemData); break;
            default: break;
        }
    }

    private void DirectoryReference(int bank, ReadOnlySpan<byte> data)
    {
        if (data.Length < TpddEntry.NameSize + 2) { Normal(TpddError.Parameter); return; }
        if (Volume is not { } volume) { Normal(TpddError.NoDisk); return; }
        if (bank >= volume.Banks) { Normal(TpddError.Bank); return; }

        byte form = data[TpddEntry.NameSize + 1];
        IReadOnlyList<TpddEntry> entries = form is 0 or 4 ? [] : volume.List(bank);
        switch (form)
        {
            case 0:
                data[..TpddEntry.NameSize].CopyTo(_reference);
                _referenceAttribute = data[TpddEntry.NameSize];
                _referenceBank = bank;
                _referenced = _reference[0] != 0;
                _listing = false;
                Access(write: false);
                EntryReturn(volume, bank, _referenced ? volume.Find(bank, _reference) : null);
                break;
            case 1 when _model == TpddModel.Tpdd1:
                // The firmware keeps one state for the reference and the listing, so a listing ends the reference.
                _referenced = false;
                _listing = true;
                _secondPass = false;
                _cursor[0] = -1;
                Access(write: false);
                EntryReturn(volume, bank, NextByAttribute(entries, data[TpddEntry.NameSize]));
                break;
            case 2 when _model == TpddModel.Tpdd1:
                if (!_listing) { Normal(TpddError.NoFileName); break; }
                EntryReturn(volume, bank, NextByAttribute(entries, data[TpddEntry.NameSize]));
                break;
            case 1:
                _cursor[bank] = 0;
                Access(write: false);
                EntryReturn(volume, bank, At(entries, 0));
                break;
            case 2:
                _cursor[bank] = Math.Min(_cursor[bank] + 1, entries.Count);
                EntryReturn(volume, bank, At(entries, _cursor[bank]));
                break;
            case 3 when _model == TpddModel.Tpdd2:
                _cursor[bank] = Math.Max(_cursor[bank] - 1, -1);
                EntryReturn(volume, bank, At(entries, _cursor[bank]));
                break;
            case 4 when _model == TpddModel.Tpdd2:
                _cursor[bank] = -1;
                EntryReturn(volume, bank, entry: null);
                break;
            default:
                Normal(_model == TpddModel.Tpdd1 ? TpddError.NoFileName : TpddError.Parameter);
                break;
        }
    }

    // The TPDD's next file in a listing, as its firmware finds it: first those whose attribute is the request's, then,
    // from the top again, those whose attribute is not, each "next" with its own request's attribute. TS-DOS asks for
    // the first with 'F' and the rest with $F6, so it gets the first file twice, and shows the second answer on.
    private TpddEntry? NextByAttribute(IReadOnlyList<TpddEntry> entries, byte attribute)
    {
        for (int i = _cursor[0] + 1; !_secondPass && i < entries.Count; i++)
        {
            if (entries[i].Attribute == attribute) { _cursor[0] = i; return entries[i]; }
        }

        if (!_secondPass)
        {
            _secondPass = true;
            _cursor[0] = -1;
        }

        for (int i = _cursor[0] + 1; i < entries.Count; i++)
        {
            if (entries[i].Attribute != attribute) { _cursor[0] = i; return entries[i]; }
        }

        _cursor[0] = entries.Count;
        return null;
    }

    private void Access(bool write)
    {
        if (write) { Writes++; } else { Reads++; }
        Accessed?.Invoke(write);
    }

    private static TpddEntry? At(IReadOnlyList<TpddEntry> entries, int index) =>
        index >= 0 && index < entries.Count ? entries[index] : null;

    // A directory entry: the name, attribute and size, all zero for no file, and the free sectors.
    private void EntryReturn(TpddVolume volume, int bank, TpddEntry? entry)
    {
        Span<byte> data = stackalloc byte[TpddEntry.NameSize + 4];
        data.Clear();
        if (entry is not null)
        {
            entry.Name.AsSpan(0, Math.Min(entry.Name.Length, TpddEntry.NameSize)).CopyTo(data);
            data[TpddEntry.NameSize] = entry.Attribute;
            BinaryPrimitives.WriteUInt16BigEndian(data[(TpddEntry.NameSize + 1)..], (ushort)entry.Size);
        }

        data[^1] = (byte)Math.Min(volume.FreeSectors(bank), 0xFF);
        Send(ReferenceReturn, data);
    }

    private void OpenFile(int bank, ReadOnlySpan<byte> data)
    {
        if (data.Length < 1 || data[0] is not (OpenWrite or OpenAppend or OpenRead))
        {
            Normal(TpddError.Parameter);
            return;
        }

        if (Volume is not { } volume) { Normal(TpddError.NoDisk); return; }
        EndFile(volume);
        if (!_referenced || bank != _referenceBank) { Normal(TpddError.NoFileName); return; }

        byte mode = data[0];
        byte error;
        switch (mode)
        {
            case OpenWrite:
                error = volume.Create(bank, _reference, _referenceAttribute);
                if (error == TpddError.None) { Access(write: true); }
                break;
            case OpenAppend:
                error = volume.BeginAppend(bank, _reference);
                break;
            default:
                error = volume.Read(bank, _reference, out _readData);
                _readOffset = 0;
                Access(write: false);
                break;
        }

        if (error == TpddError.None) { _openMode = mode; }
        Normal(error);
    }

    private void CloseFile()
    {
        EndReference();
        if (Volume is { } volume) { EndFile(volume); }
        Normal(TpddError.None);
    }

    private void EndFile(TpddVolume volume)
    {
        if (_openMode is OpenWrite or OpenAppend) { volume.EndWrite(); }
        _openMode = 0;
        _readData = [];
        _readOffset = 0;
    }

    private void ReadFile()
    {
        if (Volume is null) { Normal(TpddError.NoDisk); return; }
        if (_openMode == 0) { Normal(TpddError.NoFileName); return; }
        if (_openMode != OpenRead) { Normal(TpddError.OpenFormatMismatch); return; }
        EndReference();
        int count = Math.Min(128, _readData.Length - _readOffset);
        Send(ReadReturn, _readData.AsSpan(_readOffset, count));
        _readOffset += count;
        Access(write: false);
    }

    private void WriteFile(ReadOnlySpan<byte> data)
    {
        if (Volume is not { } volume) { Normal(TpddError.NoDisk); return; }
        if (_openMode == 0) { Normal(TpddError.NoFileName); return; }
        if (_openMode is not (OpenWrite or OpenAppend)) { Normal(TpddError.OpenFormatMismatch); return; }
        if (data.Length is < 1 or > 128) { Normal(TpddError.Parameter); return; }
        EndReference();
        byte error = volume.Append(data);
        if (error == TpddError.None) { Access(write: true); }
        Normal(error);
    }

    private void DeleteFile(int bank)
    {
        if (Volume is not { } volume) { Normal(TpddError.NoDisk); return; }
        if (!_referenced || bank != _referenceBank) { Normal(TpddError.NoFileName); return; }
        EndFile(volume);
        byte error = volume.Delete(bank, _reference);
        if (error == TpddError.None) { Access(write: true); }
        EndReference();
        Normal(error);
    }

    // The TPDD's firmware forgets the reference and any listing once a file is read, written, closed or deleted; a file
    // read or written stays open. The TPDD-2 keeps its reference.
    private void EndReference()
    {
        if (_model != TpddModel.Tpdd1) { return; }
        _referenced = false;
        _listing = false;
    }

    private void RenameFile(int bank, ReadOnlySpan<byte> data)
    {
        if (data.Length < TpddEntry.NameSize + 1) { Normal(TpddError.Parameter); return; }
        if (Volume is not { } volume) { Normal(TpddError.NoDisk); return; }
        if (!_referenced || bank != _referenceBank) { Normal(TpddError.NoFileName); return; }
        EndFile(volume);
        byte error = volume.Rename(bank, _reference, data[..TpddEntry.NameSize], data[TpddEntry.NameSize]);
        if (error == TpddError.None)
        {
            data[..TpddEntry.NameSize].CopyTo(_reference);
            Access(write: true);
        }

        Normal(error);
    }

    private void Format()
    {
        if (Volume is not { } volume) { Normal(TpddError.NoDisk); return; }
        EndFile(volume);
        Forget();
        byte error = volume.Format();
        if (error == TpddError.None) { Access(write: true); }
        Normal(error);
    }

    private void ReportCondition()
    {
        byte condition = 0;
        if (Volume is null) { condition |= 0x04; } else if (Volume.IsWriteProtected) { condition |= 0x02; }
        Send(ConditionReturn, [condition]);
    }

    private void Normal(byte error) => Send(NormalReturn, [error]);

    private void Send(byte format, ReadOnlySpan<byte> data)
    {
        Debug.Assert(data.Length <= 0xFF);
        byte sum = (byte)(format + data.Length);
        Output?.Invoke(format);
        Output?.Invoke((byte)data.Length);
        foreach (byte value in data)
        {
            sum += value;
            Output?.Invoke(value);
        }

        Output?.Invoke((byte)~sum);
    }

    // The TPDD-2's sector buffer.
    private void LoadOrCommit(ReadOnlySpan<byte> data)
    {
        if (data.Length < 5) { BufferResult(TpddError.Parameter); return; }
        if (Volume is null) { BufferResult(TpddError.NoDisk); return; }
        if (Volume is not TpddDirectory { Disk: { } disk }) { BufferResult(TpddError.NotFormatted); return; }
        int track = (data[1] << 8) | data[2];
        int sector = data[4];
        if (track >= disk.SectorCount / 2 || sector > 1) { BufferResult(TpddError.Parameter); return; }
        int physical = (track * 2) + sector;
        switch (data[0])
        {
            case 0:
                Array.Clear(_ram);
                BinaryPrimitives.WriteUInt16BigEndian(_ram, BufferDataOffset + TpddDisk.SectorSize);
                _ram[2] = (byte)physical;
                disk.Id(physical).CopyTo(_ram.AsSpan(BufferIdOffset));
                _ram[BufferExtraOffset] = disk.Extra(physical);
                disk.Data(physical).CopyTo(_ram.AsSpan(BufferDataOffset));
                Access(write: false);
                BufferResult(TpddError.None);
                break;
            case 1 or 2:
                if (disk.IsWriteProtected) { BufferResult(TpddError.WriteProtected); return; }
                disk.WriteId(physical, 0, _ram.AsSpan(BufferIdOffset, TpddDisk.IdSize));
                disk.WriteExtra(physical, _ram[BufferExtraOffset]);
                disk.WriteData(physical, 0, _ram.AsSpan(BufferDataOffset, TpddDisk.SectorSize));
                Access(write: true);
                BufferResult(TpddError.None);
                break;
            default:
                BufferResult(TpddError.Parameter);
                break;
        }
    }

    private void BufferResult(byte error) => Send(BufferReturn, [error]);

    private void WriteMemory(ReadOnlySpan<byte> data)
    {
        if (data.Length < 3) { BufferResult(TpddError.Parameter); return; }
        ReadOnlySpan<byte> bytes = data[3..];
        if (Locate(data[0], (data[1] << 8) | data[2], bytes.Length, 127) is not int offset)
        {
            BufferResult(TpddError.Parameter);
            return;
        }

        if (offset >= 0) { bytes.CopyTo(_ram.AsSpan(offset)); }
        BufferResult(TpddError.None);
    }

    private void ReadMemory(ReadOnlySpan<byte> data)
    {
        if (data.Length < 4) { BufferResult(TpddError.Parameter); return; }
        int length = data[3];
        if (Locate(data[0], (data[1] << 8) | data[2], length, 252) is not int offset)
        {
            BufferResult(TpddError.Parameter);
            return;
        }

        Span<byte> result = stackalloc byte[3 + length];
        result.Clear();
        data[..3].CopyTo(result);
        if (offset >= 0) { _ram.AsSpan(offset, length).CopyTo(result[3..]); }
        Send(MemoryReadReturn, result);
    }

    // Where in the drive's RAM an access falls: area 0 is the buffer's data, area 1 the drive's memory, of which only
    // the RAM at $8000 is kept (-1 for an access wholly outside it); null for an access out of range.
    private static int? Locate(int area, int address, int length, int most)
    {
        if (length > most) { return null; }
        switch (area)
        {
            case 0:
                return address + length <= TpddDisk.SectorSize ? BufferDataOffset + address : null;
            case 1 when address + length <= RamAddress || address >= RamAddress + RamSize:
                return -1;
            case 1:
                // Within the RAM, or an access that straddles its ends, which is refused.
                return address >= RamAddress && address + length <= RamAddress + RamSize ? address - RamAddress : null;
            default:
                return null;
        }
    }

    // The TPDD's FDC-emulation mode.
    private void EnterFdc()
    {
        if (Volume is { } volume) { EndFile(volume); }
        _fdc = true;
        _line.Clear();
        _fdcAwaiting = 0;
    }

    private void ReceiveFdc(byte value)
    {
        if (_fdcAwaiting > 0)
        {
            ContinueFdc(value);
            return;
        }

        if (value != CarriageReturn)
        {
            // A line keeps its last 32 characters, so stray bytes before a command do not crowd it out.
            if (_line.Length >= 32) { _line.Remove(0, 1); }
            _line.Append((char)value);
            return;
        }

        string line = _line.ToString();
        _line.Clear();
        RunFdc(line);
    }

    private void RunFdc(string line)
    {
        // The command is the first letter the mode knows; a line with none is an unknown command.
        int start = line.IndexOfAny(['M', 'D', 'F', 'G', 'A', 'R', 'S', 'B', 'C', 'W', 'X']);
        if (start < 0) { FdcResult(FdcCommand, 0, 0); return; }
        char command = line[start];
        string[] parameters = line[(start + 1)..].Replace(" ", "", StringComparison.Ordinal).Split(',');
        int physical = Number(parameters, 0, command is 'F' or 'G' ? 3 : 0);
        int logical = Number(parameters, 1, 1);
        if (command == 'M')
        {
            // M1 returns to operation mode; neither answers.
            if (physical == 1) { _fdc = false; }
            return;
        }

        if (command == 'D')
        {
            int condition = 0;
            if (Volume is null) { condition |= 0x80; } else if (Volume.IsWriteProtected) { condition |= 0x20; }
            FdcResult(0, condition, 0);
            return;
        }

        if (physical < 0 || logical < 0) { FdcResult(FdcParameter, 0xFF, 0); return; }
        if (physical > 79 && command is not ('F' or 'G')) { FdcResult(FdcPhysicalHigh, 0xFF, 0); return; }
        if (logical < 1) { FdcResult(FdcLogicalLow, physical, 0); return; }
        if (logical > 20) { FdcResult(FdcLogicalHigh, physical, 0); return; }

        if (Volume is null) { FdcResult(FdcNoDisk, 0, 0); return; }
        if (Volume is not TpddDirectory { Disk: { } disk }) { FdcResult(FdcNotFormatted, 0, 0); return; }

        switch (command)
        {
            case 'F' or 'G':
                if (physical > 6) { FdcResult(FdcSizeCodeHigh, 0, 0); return; }
                if (disk.IsWriteProtected) { FdcResult(FdcWriteProtected, 0, 0); return; }
                Volume.EndWrite();
                disk.FormatSectors(physical);
                Access(write: true);
                FdcResult(0, 0, 0);
                return;
            case 'S':
                Await(command, 0, 1, TpddDisk.IdSize);
                FdcResult(0, 0, 0);
                return;
        }

        int size = disk.LogicalSize(physical);
        if (command is 'R' or 'W' or 'X' && logical * size > TpddDisk.SectorSize)
        {
            FdcResult(FdcLogicalHigh, physical, size);
            return;
        }

        if (command is 'B' or 'C' or 'W' or 'X' && disk.IsWriteProtected)
        {
            FdcResult(FdcWriteProtected, physical, size);
            return;
        }

        int awaiting = command switch
        {
            'A' or 'R' => 1,
            'B' or 'C' => TpddDisk.IdSize,
            _ => size
        };

        Await(command, physical, logical, awaiting);
        FdcResult(0, physical, size);
    }

    private void Await(char command, int physical, int logical, int count)
    {
        _fdcCommand = command;
        _fdcSector = physical;
        _fdcLogical = logical;
        _fdcAwaiting = count;
        _fdcData.Clear();
    }

    private void ContinueFdc(byte value)
    {
        if (Volume is not TpddDirectory { Disk: { } disk })
        {
            _fdcAwaiting = 0;
            return;
        }

        int size = disk.LogicalSize(_fdcSector);
        if (_fdcCommand is 'A' or 'R')
        {
            // A carriage return asks for the data; anything else drops it.
            _fdcAwaiting = 0;
            if (value != CarriageReturn) { return; }
            ReadOnlySpan<byte> bytes = _fdcCommand == 'A' ? disk.Id(_fdcSector) : disk.Data(_fdcSector);
            if (_fdcCommand == 'R') { bytes = bytes.Slice((_fdcLogical - 1) * size, size); }
            Access(write: false);
            foreach (byte b in bytes) { Output?.Invoke(b); }
            return;
        }

        _fdcData.Add(value);
        if (--_fdcAwaiting > 0) { return; }

        ReadOnlySpan<byte> data = [.. _fdcData];
        if (_fdcCommand != 'S' && disk.IsWriteProtected)
        {
            // Protected since the command was taken.
            FdcResult(FdcWriteProtected, _fdcSector, size);
            return;
        }

        switch (_fdcCommand)
        {
            case 'S':
                Access(write: false);
                for (int sector = 0; sector < disk.SectorCount; sector++)
                {
                    if (disk.Id(sector).SequenceEqual(data))
                    {
                        FdcResult(0, sector, disk.LogicalSize(sector));
                        return;
                    }
                }

                FdcResult(FdcIdNotFound, 0xFF, size);
                return;
            case 'B' or 'C':
                Volume.EndWrite();
                disk.WriteId(_fdcSector, 0, data);
                Access(write: true);
                FdcResult(0, _fdcSector, size);
                return;
            default:
                Volume.EndWrite();
                disk.WriteData(_fdcSector, (_fdcLogical - 1) * size, data);
                Access(write: true);
                FdcResult(0, _fdcSector, size);
                return;
        }
    }

    private static int Number(string[] parameters, int index, int fallback) =>
        index < parameters.Length && int.TryParse(parameters[index], Style, CultureInfo.InvariantCulture, out int value)
            ? value
            : fallback;

    private const NumberStyles Style = NumberStyles.AllowLeadingSign;

    private void FdcResult(int error, int sector, int length)
    {
        // F's and G's size code, in an error's reply, can be past two digits; it replies as $FF.
        sector = sector is >= 0 and <= 0xFF ? sector : 0xFF;
        foreach (char c in $"{error:X2}{sector:X2}{length:X4}") { Output?.Invoke((byte)c); }
    }
}
