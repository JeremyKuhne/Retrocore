// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;
using System.Globalization;

namespace Retrocore.Machines.Chips.ProFile;

/// <summary>
///  Apple's ProFile hard disk as its host's interface sees it: the Z8 controller's side of the CMD-BSY handshake, its
///  one-block buffer, and the blocks of an image.
/// </summary>
/// <remarks>
///  <para>
///   The host and the ProFile talk through a data port and two lines: CMD, which the host raises, and BSY, which the
///   ProFile raises (the Lisa's parallel port drives and reads them as the active-low CMD/ and BSY/). Each exchange
///   is a handshake: the host raises CMD; the ProFile raises BSY with a response byte on the port saying what it is
///   ready for; the host answers $55 to go on (or $AA to refuse) and drops CMD; the ProFile does what it said and
///   drops BSY. A read or write of a block takes these handshakes:
///  </para>
///  <para>
///   Response 1 is ready for a command: the host then writes six bytes into the buffer, the command (0 read, 1
///   write, 2 write and verify), the three-byte block number, the retry count and the sparing threshold. For a read,
///   response 2: the ProFile reads the block, and the buffer holds four status bytes and then the block, its 512 bytes
///   of data and 20 tag bytes in the host's order (below), which the host reads. For a write, response 3 (4 to
///   verify): the host writes the block's data and tags into the buffer, in its order; at the next handshake,
///   response 6, the ProFile writes the block, and the buffer holds the four status bytes.
///  </para>
///  <para>
///   Any other command byte, such as the $FF that Apple's SOS driver sends after its last block, ends the exchange
///   with no response. Block $FFFFFF is the ProFile's own identification block: its name, type, firmware revision,
///   size and spares. The status bytes are all zero for success; a block past the end, or a write to a locked image,
///   sets bit 0 of the first ("operation unsuccessful"), which is all a ProFile can say: Apple II ProDOS hears an I/O
///   error ($27) and SOS an I/O error, as neither can be told the disk is write-protected.
///  </para>
///  <para>
///   A block is 532 bytes on the disk, which the host splits into 512 of data and 20 of tags. Apple II and III hosts
///   take the data first and the tags after; the Lisa takes the tags first, which <c>tagsFirst</c> sets. The tags are
///   kept when the image is an <see cref="ITaggedBlockDevice"/> with 20-byte tags, and otherwise read as zeros and
///   are lost when written. With no image it is not connected, which the host's interface reports.
///  </para>
///  <para>
///   Given the clock's ticks a second, a read or write keeps BSY up after the host's acknowledgement for as long as
///   the drive would take, from Apple's specifications (technical note 1128): 16 sectors a track at 3,600 rpm on 4
///   surfaces, with an average seek of 180 ms over the 5 MB drive's 152 tracks (85 ms over the 10 MB drive's 306).
///   A block's track is its number over 64, 16 sectors on each surface; a seek takes the average seek's share for
///   each track it crosses, the average seek crossing a third of the tracks; then half a revolution to reach the
///   sector, as the sector order isn't known, and a sector's time to read or write it. Its identification block takes
///   only the sector's time. Without the clock's rate, as for the Apple II's and Apple III's cards, the drive answers
///   at once.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class ProFileDrive : IBlockStorage, IMediumSlot, IBlankMediumSource
{
    /// <summary>
    ///  The largest blank ProFile size, in megabytes, that can be created with the current in-memory image codecs.
    /// </summary>
    public const int MostBlankMegabytes = 64;

    // LisaEm's DiskCopy images first, as the more widely read; then the hardware emulators' raw images. Declared before
    // the blanks, as static fields start in order.
    private static readonly string[] s_lisaFormats = ["dc42", "image"];

    /// <summary>
    ///  Gets the Lisa's blank ProFiles: Apple's 5 MB and 10 MB drives, 16 MB and 32 MB ones as the hardware ProFile
    ///  emulators make, and any other whole number of megabytes up to <see cref="MostBlankMegabytes"/> for an
    ///  in-memory blank, their blocks
    ///  and tags all zeros, as a drive fresh from the factory's format, for the Lisa's software to initialize.
    /// </summary>
    public static IReadOnlyList<BlankMedium> LisaBlanks { get; } =
    [
        new()
        {
            Id = "5MB",
            Label = "5 MB",
            Description = "9,728 blocks, as Apple's ProFile",
            Formats = s_lisaFormats
        },
        new()
        {
            Id = "10MB",
            Label = "10 MB",
            Description = "19,456 blocks, as the Lisa 2/10's",
            Formats = s_lisaFormats
        },
        new()
        {
            Id = "16MB",
            Label = "16 MB",
            Description = "32,768 blocks",
            Formats = s_lisaFormats
        },
        new()
        {
            Id = "32MB",
            Label = "32 MB",
            Description = "65,536 blocks",
            Formats = s_lisaFormats
        },
        new()
        {
            Id = "MB",
            Label = "Other size...",
            Description = $"Whole megabytes, from 1 to {MostBlankMegabytes}",
            Formats = s_lisaFormats,
            Size = new()
            {
                Unit = "MB",
                Minimum = 1,
                Maximum = MostBlankMegabytes,
                Default = 64
            }
        },
    ];

    /// <summary>
    ///  Gets the blocks of a ProFile of a whole number of megabytes: Apple's 9,728 and 19,456 for 5 MB and 10 MB, and
    ///  2,048 a megabyte for any other.
    /// </summary>
    /// <param name="megabytes">The megabytes, from 1 to <see cref="MostBlankMegabytes"/>.</param>
    /// <returns>The blocks, whole groups of 16 so that a DiskCopy image holds them.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The megabytes are out of that range.</exception>
    public static int BlocksOf(int megabytes)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(megabytes, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(megabytes, MostBlankMegabytes);
        return megabytes switch
        {
            5 => (int)FiveMegabyteBlocks,
            10 => 2 * (int)FiveMegabyteBlocks,
            _ => megabytes * 2048
        };
    }

    /// <summary>
    ///  The response to a handshake while idle: ready for a command.
    /// </summary>
    public const byte ReadyForCommand = 1;

    /// <summary>
    ///  The response to a read command: the block is in the buffer, after the status.
    /// </summary>
    public const byte ReadResponse = 2;

    /// <summary>
    ///  The response to a write command: ready for the data.
    /// </summary>
    public const byte WriteResponse = 3;

    /// <summary>
    ///  The response to a write-and-verify command: ready for the data.
    /// </summary>
    public const byte WriteVerifyResponse = 4;

    /// <summary>
    ///  The response once the data of a write is in: the block is written at the acknowledgement.
    /// </summary>
    public const byte WriteDataResponse = 6;

    /// <summary>
    ///  The host's answer that goes on with a handshake.
    /// </summary>
    public const byte Acknowledge = 0x55;

    /// <summary>
    ///  The ProFile's own identification block.
    /// </summary>
    public const uint IdentificationBlock = 0xFFFFFF;

    /// <summary>
    ///  The largest image a ProFile can hold: its 24-bit block numbers, less the two it keeps for itself.
    /// </summary>
    public const uint MaximumBlocks = 0xFFFFFE;

    private const int StatusLength = 4;
    private const int DataLength = 512;
    private const int TagLength = 20;
    private const int BufferLength = StatusLength + DataLength + TagLength;
    private const byte OperationFailed = 0x01;

    // The drive's geometry and timing: Apple's technical note 1128.
    private const int SectorsPerTrack = 16;
    private const int Surfaces = 4;
    private const int RevolutionsPerMinute = 3600;
    private const uint FiveMegabyteBlocks = 0x2600;
    private const int FiveMegabyteTracks = 152;
    private const int TenMegabyteTracks = 306;
    private const int FiveMegabyteAverageSeekMilliseconds = 180;
    private const int TenMegabyteAverageSeekMilliseconds = 85;

    private readonly byte[] _buffer = new byte[BufferLength];
    [NotState("Set as the machine is built")]
    private readonly Func<long> _clock;
    private readonly long _activityTime;
    private readonly bool _tagsFirst;
    private readonly long _ticksPerSecond;

    [NotState("The disk, which the state keeps itself")]
    private IBlockDevice? _image;
    [NotState("The disk, which the state keeps itself")]
    private string _label = "";
    [NotState("The disk, which the state keeps itself")]
    private string _format = "";
    private bool _changed;
    private ProFilePhase _phase;
    private byte _response;
    private byte _answer;
    private (byte Command, uint Block) _command;
    private int _pointer;
    private uint? _lastBlock;
    private bool _lastWrite;
    private long _lastTime = long.MinValue;
    private long _readyTime;
    private int _track;

    /// <summary>
    ///  Creates a drive with no image.
    /// </summary>
    /// <param name="id">The device's identifier, such as <c>slot4profile</c>.</param>
    /// <param name="name">The name the machine's documentation uses, such as <c>.PROFILE</c>.</param>
    /// <param name="controller">The host's interface that drives it, such as a card or a port.</param>
    /// <param name="clock">The machine's time, in any unit, for <see cref="Activity"/>.</param>
    /// <param name="activityTime">How long a block shows as reading or writing, in the clock's unit.</param>
    /// <param name="tagsFirst">
    ///  Whether the host takes a block's tags before its data, as the Lisa does, rather than after.
    /// </param>
    /// <param name="formats">
    ///  The image formats the drive takes, or null for the Apple II's and Apple III's: <c>po</c>, <c>hdv</c> and
    ///  <c>2mg</c>.
    /// </param>
    /// <param name="saveFormats">
    ///  The image formats the host saves the drive's image to, or null for the same as <paramref name="formats"/>; with
    ///  none, the drive doesn't offer to save.
    /// </param>
    /// <param name="ticksPerSecond">
    ///  The clock's ticks a second, for the drive's seek, rotation and transfer times, or 0 for a drive that answers
    ///  at once.
    /// </param>
    /// <param name="blanks">
    ///  The blank ProFiles the drive makes, such as <see cref="LisaBlanks"/>, each id a whole number of megabytes and
    ///  <c>MB</c> (or <c>MB</c> alone for a chosen size), or null for none.
    /// </param>
    public ProFileDrive(
        string id,
        string name,
        string controller,
        Func<long> clock,
        long activityTime,
        bool tagsFirst = false,
        IReadOnlyList<string>? formats = null,
        IReadOnlyList<string>? saveFormats = null,
        long ticksPerSecond = 0,
        IReadOnlyList<BlankMedium>? blanks = null)
    {
        ArgumentNullException.ThrowIfNull(clock);
        ArgumentOutOfRangeException.ThrowIfNegative(ticksPerSecond);
        _ticksPerSecond = ticksPerSecond;
        Id = id;
        _clock = clock;
        _activityTime = activityTime;
        _tagsFirst = tagsFirst;
        IReadOnlyList<string> saves = saveFormats ?? formats ?? ["po", "hdv", "2mg"];
        Info = new()
        {
            Name = name,
            Description = Describe(0),
            Controller = controller,
            Formats = formats ?? ["po", "hdv", "2mg", "chd"],
            SaveFormats = saves,
            Blanks = blanks ?? [],
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | (saves.Count > 0 ? MediaOperations.Save : 0)
        };
    }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.BlockStorage;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The description follows the image's size: Apple's 5 MB and 10 MB ProFiles, or a larger drive that answers as
    ///   one, as the hardware ProFile emulators make.
    ///  </para>
    /// </remarks>
    [NotState("The disk, which the state keeps itself")]
    public DeviceInfo Info { get; private set; }

    /// <summary>
    ///  Gets what a ProFile holding an image of a size is: Apple's 5 MB drive up to its 9,728 blocks, the 10 MB drive up
    ///  to its 19,456, and otherwise a larger drive that answers as a ProFile, by its megabytes.
    /// </summary>
    /// <param name="blocks">The image's blocks, or 0 for none.</param>
    /// <returns>The description.</returns>
    public static string Describe(long blocks) => blocks switch
    {
        0 => "ProFile hard disk",
        <= FiveMegabyteBlocks => "ProFile 5 MB hard disk",
        <= 2 * FiveMegabyteBlocks => "ProFile 10 MB hard disk",
        _ => $"{(blocks / 2048.0).ToString("0.#", CultureInfo.InvariantCulture)} MB hard disk answering as a ProFile"
    };

    /// <inheritdoc/>
    public MediaState? Media => _image is null
        ? null
        : new(_label, _format, _image.IsReadOnly, _image is IMedium medium ? medium.IsDirty : _changed);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The image is a medium a host saves when it is one of the block media, such as a
    ///   <see cref="MemoryBlockDevice"/>, a <see cref="Disk35Disk"/> or a <see cref="TaggedBlockDevice"/>; any other
    ///   block device is not.
    ///  </para>
    /// </remarks>
    public IMedium? Medium => _image as IMedium;

    /// <inheritdoc/>
    [NotState("The disk, which the state keeps itself")]
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => _lastBlock is null || _clock() - _lastTime > _activityTime
        ? DeviceActivity.Idle
        : _lastWrite ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public long BlockCount => _image?.BlockCount ?? 0;

    /// <inheritdoc/>
    public long? LastBlock => _lastBlock;

    /// <summary>
    ///  Gets the image, or null when there is none.
    /// </summary>
    public IBlockDevice? Image => _image;

    /// <summary>
    ///  Gets whether a ProFile is connected: it is when it has an image.
    /// </summary>
    public bool Connected => _image is not null;

    /// <summary>
    ///  Gets whether BSY is high: the ProFile is in a handshake, its response on the port, or is reading or writing a
    ///  block.
    /// </summary>
    public bool Busy => Current is ProFilePhase.Responding or ProFilePhase.Working;

    /// <summary>
    ///  Gets the time, in the clock's unit, when the block the drive is reading or writing is done and BSY drops, or
    ///  null when it isn't working on one. A time already reached stays until the drive is settled
    ///  (<see cref="Settle"/>) or its data or CMD is next taken, so a host that runs to it can follow BSY dropping
    ///  then.
    /// </summary>
    public long? ReadyTime => _phase == ProFilePhase.Working ? _readyTime : null;

    /// <summary>
    ///  Gets whether CMD is high, as the host last set it.
    /// </summary>
    public bool CommandLine { get; private set; }

    /// <summary>
    ///  Puts an image in the drive, as connecting a ProFile that holds it.
    /// </summary>
    /// <param name="image">The blocks, at most <see cref="MaximumBlocks"/>.</param>
    /// <param name="label">What the host calls the image, such as its path.</param>
    /// <param name="format">The image's format, such as <c>PO</c>.</param>
    /// <exception cref="ArgumentException">The image is too large.</exception>
    public void Insert(IBlockDevice image, string label, string format)
    {
        ArgumentNullException.ThrowIfNull(image);
        if (image.BlockCount > MaximumBlocks)
        {
            throw new ArgumentException($"A ProFile holds at most {MaximumBlocks} blocks.", nameof(image));
        }

        _image = image;
        Info = Info with { Description = Describe(image.BlockCount) };
        MountGeneration = MountGenerations.Next();
        _label = label ?? "";
        _format = format ?? "";
        _changed = false;
        _lastBlock = null;
        Reset();
    }

    /// <summary>
    ///  Takes the image out, as disconnecting the ProFile.
    /// </summary>
    public void Eject()
    {
        if (_image is not null) { MountGeneration = MountGenerations.Next(); }
        _image = null;
        Info = Info with { Description = Describe(0) };
        _label = _format = "";
        _changed = false;
        _lastBlock = null;
        Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A blank ProFile is tagged blocks, 20 tag bytes to each, as the Lisa reads and writes them, all zeros.
    ///  </para>
    /// </remarks>
    public IMedium CreateBlank(string kind, int? size)
    {
        BlankMedium blank = Info.Blanks.FirstOrDefault(candidate => candidate.Id == kind)
            ?? throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind));

        int megabytes;
        if (blank.Size is { } range)
        {
            megabytes = size is { } chosen && range.Holds(chosen)
                ? chosen
                : throw new ArgumentException(
                    $"A blank {Info.Name} is from {range.Minimum} to {range.Maximum} {range.Unit}, not {size?.ToString(CultureInfo.InvariantCulture) ?? "none"}.",
                    nameof(size));
        }
        else
        {
            if (size is not null)
            {
                throw new ArgumentException($"A {blank.Label} {Info.Name} has one size.", nameof(size));
            }

            megabytes = int.Parse(kind.AsSpan(0, kind.Length - 2), NumberStyles.None, CultureInfo.InvariantCulture);
        }

        return new TaggedBlockDevice((uint)BlocksOf(megabytes), ProFileImage.TagSize);
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) =>
        Insert(medium as IBlockDevice ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)), label, format);

    /// <inheritdoc/>
    public IMedium? Unmount()
    {
        IMedium? medium = Medium;
        Eject();
        return medium;
    }

    /// <summary>
    ///  Locks or unlocks the image, as a switch that refuses writes would: a ProFile has no write-protect tab, so a
    ///  write to a locked image fails as a failed write does.
    /// </summary>
    /// <param name="writeProtected">Whether the image is locked.</param>
    /// <exception cref="InvalidOperationException">The drive is empty, or its image cannot be unlocked.</exception>
    public void SetWriteProtected(bool writeProtected)
    {
        if (_image is not IMedium medium)
        {
            throw new InvalidOperationException(_image is null ? $"{Info.Name} is empty." : $"{Info.Name}'s image cannot be unlocked.");
        }

        medium.IsWriteProtected = writeProtected;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole = true)
    {
        if (_image is not IMedium medium)
        {
            throw new InvalidOperationException(
                _image is null ? $"{Info.Name} is empty." : $"{Info.Name}'s image cannot be saved.");
        }

        if (whole) { medium.MarkSaved(); }
        else { medium.MarkChanged(); }

        _label = label;
        _format = format;
    }

    /// <summary>
    ///  Resets the ProFile's controller, as the host's reset line does: it forgets any exchange and drops BSY, and its
    ///  timing takes the heads as on track 0.
    /// </summary>
    public void Reset()
    {
        _phase = ProFilePhase.Idle;
        _track = 0;
        _pointer = 0;
        _answer = 0;
    }

    /// <summary>
    ///  Sets CMD. Raising it starts a handshake; dropping it ends one, doing what the response said when the host
    ///  answered <see cref="Acknowledge"/>.
    /// </summary>
    /// <param name="high">Whether CMD is high.</param>
    public void SetCommand(bool high)
    {
        if (high == CommandLine) { return; }
        CommandLine = high;
        if (!Connected) { return; }
        Settle();
        if (_phase == ProFilePhase.Working)
        {
            // The drive answers a handshake once it is done (Settle).
            return;
        }

        if (high)
        {
            Raise();
        }
        else if (_phase == ProFilePhase.Responding)
        {
            Answer();
        }
    }

    /// <summary>
    ///  Reads the port: the response during a handshake, 0 while the drive works on a block, otherwise the next byte of
    ///  the buffer.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte ReadData()
    {
        Settle();
        if (_phase == ProFilePhase.Working) { return 0; }
        if (_phase == ProFilePhase.Responding) { return _response; }
        if (_pointer >= BufferLength) { return 0; }
        return _buffer[_pointer++];
    }

    /// <summary>
    ///  Gets the byte on the port without taking it: the response during a handshake, otherwise the buffer's next byte,
    ///  which <see cref="ReadData"/> then returns.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte PeekData() => Current switch
    {
        ProFilePhase.Working => 0,
        ProFilePhase.Responding => _phase == ProFilePhase.Working ? ReadyForCommand : _response,
        _ => _pointer < BufferLength ? _buffer[_pointer] : (byte)0
    };

    /// <summary>
    ///  Writes the port: the host's answer during a handshake, nothing while the drive works on a block, otherwise the
    ///  next byte of the buffer.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteData(byte value)
    {
        Settle();
        if (_phase == ProFilePhase.Working) { return; }
        if (_phase == ProFilePhase.Responding)
        {
            _answer = value;
            return;
        }

        if (_pointer < BufferLength) { _buffer[_pointer++] = value; }
    }

    // CMD went up: respond to what the host has given since the last handshake.
    private void Raise()
    {
        byte response;
        switch (_phase)
        {
            case ProFilePhase.Command:
                response = _buffer[0] switch
                {
                    0 => ReadResponse,
                    1 => WriteResponse,
                    2 => WriteVerifyResponse,
                    _ => 0
                };

                if (response == 0)
                {
                    _phase = ProFilePhase.Idle;
                    return;
                }

                // The command bytes stay apart from the buffer, which the block's data fills next.
                _command = (_buffer[0], (uint)((_buffer[1] << 16) | (_buffer[2] << 8) | _buffer[3]));
                break;
            case ProFilePhase.WriteData:
                response = WriteDataResponse;
                break;
            default:
                response = ReadyForCommand;
                break;
        }

        _response = response;
        _answer = 0;
        _phase = ProFilePhase.Responding;
    }

    // CMD went down during a handshake: go on as the response said, or forget the exchange if the host refused.
    private void Answer()
    {
        _pointer = 0;
        if (_answer != Acknowledge)
        {
            _phase = ProFilePhase.Idle;
            return;
        }

        switch (_response)
        {
            case ReadyForCommand:
                _phase = ProFilePhase.Command;
                break;
            case ReadResponse:
                Read(_command.Block);
                Work(_command.Block);
                break;
            case WriteResponse or WriteVerifyResponse:
                _phase = ProFilePhase.WriteData;
                break;
            case WriteDataResponse:
                Write(_command.Block);
                Work(_command.Block);
                break;
        }
    }

    // The block is read or written, its result in the buffer; BSY stays up for the drive's time to reach and pass it.
    private void Work(uint block)
    {
        _phase = ProFilePhase.Result;
        if (_ticksPerSecond == 0) { return; }

        bool ten = BlockCount > FiveMegabyteBlocks;
        int tracks = ten ? TenMegabyteTracks : FiveMegabyteTracks;
        long revolution = _ticksPerSecond * 60 / RevolutionsPerMinute;
        long sector = revolution / SectorsPerTrack;
        long time = sector;
        if (block < BlockCount)
        {
            int track = (int)Math.Min(block / (SectorsPerTrack * Surfaces), (uint)(tracks - 1));
            int seekMilliseconds = ten ? TenMegabyteAverageSeekMilliseconds : FiveMegabyteAverageSeekMilliseconds;
            long averageSeek = _ticksPerSecond * seekMilliseconds / 1000;
            time += (averageSeek * Math.Abs(track - _track) * 3 / tracks) + (revolution / 2);
            _track = track;
        }

        _readyTime = _clock() + time;
        _phase = ProFilePhase.Working;
    }

    // The phase as it is now, without changing it: a read or write whose time has passed is done, and answering a
    // handshake the host started meanwhile (with ReadyForCommand, as Raise does from Result).
    private ProFilePhase Current => _phase != ProFilePhase.Working || _clock() < _readyTime
        ? _phase
        : CommandLine ? ProFilePhase.Responding : ProFilePhase.Result;

    /// <summary>
    ///  Ends a read or write whose time has passed, as the drive does when it drops BSY, answering a handshake the host
    ///  started meanwhile. Taking the drive's data or setting CMD does it first; reading <see cref="Busy"/> and
    ///  <see cref="PeekData"/> only show it.
    /// </summary>
    public void Settle()
    {
        if (_phase != ProFilePhase.Working || _clock() < _readyTime) { return; }
        _phase = ProFilePhase.Result;
        if (CommandLine) { Raise(); }
    }

    private void Read(uint block)
    {
        Array.Clear(_buffer);
        Span<byte> data = _buffer.AsSpan(StatusLength + (_tagsFirst ? TagLength : 0), DataLength);
        Span<byte> tags = _buffer.AsSpan(StatusLength + (_tagsFirst ? 0 : DataLength), TagLength);
        if (block == IdentificationBlock)
        {
            // The drive sends the block as it is, whichever part a host calls its tags.
            Identify(_buffer.AsSpan(StatusLength, DataLength));
        }
        else if (_image is { } image && block < image.BlockCount)
        {
            image.ReadBlock(block, data);
            if (image is ITaggedBlockDevice { TagSize: TagLength } tagged) { tagged.ReadTags(block, tags); }
            Touch(block, write: false);
        }
        else if (block != IdentificationBlock - 1)
        {
            _buffer[0] = OperationFailed;
        }
    }

    private void Write(uint block)
    {
        bool done = false;
        if (_image is { IsReadOnly: false } image && block < image.BlockCount)
        {
            image.WriteBlock(block, _buffer.AsSpan(_tagsFirst ? TagLength : 0, DataLength));
            if (image is ITaggedBlockDevice { TagSize: TagLength } tagged)
            {
                tagged.WriteTags(block, _buffer.AsSpan(_tagsFirst ? 0 : DataLength, TagLength));
            }

            _changed = true;
            Touch(block, write: true);
            done = true;
        }

        Array.Clear(_buffer);
        if (!done) { _buffer[0] = OperationFailed; }
    }

    private void Touch(uint block, bool write)
    {
        _lastBlock = block;
        _lastWrite = write;
        _lastTime = _clock();
    }

    // The identification block: the name, the device type (0 for 5 MB, $10 for 10 MB), the firmware revision, the
    // blocks, the bytes in a block with its tags, the spare blocks and those used, and the bad blocks.
    private void Identify(Span<byte> data)
    {
        "PROFILE      "u8.CopyTo(data);
        uint blocks = (uint)BlockCount;
        data[15] = blocks > 0x2600 ? (byte)0x10 : (byte)0x00;
        data[16] = 0x03;
        data[17] = 0x98;
        data[18] = (byte)(blocks >> 16);
        data[19] = (byte)(blocks >> 8);
        data[20] = (byte)blocks;
        data[21] = (DataLength + TagLength) >> 8;
        data[22] = (DataLength + TagLength) & 0xFF;
        data[23] = 0x20;
    }
}
