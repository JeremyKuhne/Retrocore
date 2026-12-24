// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;
using Line = Retrocore.Machines.Macintosh.MacHardDisk20Line;
using Phase = Retrocore.Machines.Macintosh.MacHardDisk20Phase;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  Apple's Hard Disk 20, the Macintosh's hard disk for the external disk drive's port: its end of the connection, on
///  the IWM's lines.
/// </summary>
/// <remarks>
///  <para>
///   Built from Apple's <em>Rigid Disk Interface Spec</em>, version 1.2a [1], and from what the driver in the Macintosh
///   Plus's ROM (<c>PlusRom.HardDisk20.asm</c>) [2] sends and takes, where the two differ. The phases 0 to 2 are the
///   state of the connection (<see cref="Line"/>), and in most states the disk answers on SENSE, where 0 is for ready.
///  </para>
///  <para>
///   <b>Messages.</b> Each byte on the line has bit 7 set, so eight carry seven: one byte with their lowest bits, the
///   first one's in bit 0, and the seven without them. It goes first to the disk and comes last from it. A message
///   starts with a sync byte, and its last byte makes the sum of all 0. The Macintosh, in [2] but not in [1], puts two
///   bytes after the sync byte of each message: how many groups of eight the message has, and how many the answer may
///   have. The Macintosh stops a message with phase 0 off, and after a sync byte the message goes on. The group that is
///   on its way then still counts, as in [2]; [1] has it come again.
///  </para>
///  <para>
///   <b>Blocks</b> have 532 bytes on the line, 20 of tags and 512 of data. An image has only the data, as those for the
///   SCSI port do: the tags that come are dropped, and those that go are 0.
///  </para>
///  <para>
///   <b>A reset</b> makes the disk test itself. [1] has it take up to two seconds, and [2] waits for SENSE to be 1
///   after them. Apple's Hard Disk 20 Test also wants to see the 0 before that, for which it looks after about two
///   seconds, so here it takes three.
///  </para>
///  <para>
///   <b>Diagnostic commands</b> are only named in [1], with what some of them take. All get an answer as long as the
///   Macintosh asks for with nothing in it but 0, for no error, and do nothing. Apple's Hard Disk 20 Test uses some,
///   and passes the disk.
///  </para>
///  <para>
///   Not from a document: a block takes a millisecond to find, where the real one's heads and turns take longer; the
///   kind of the device in its identity, 1; and its icon.
///  </para>
/// </remarks>
internal sealed class MacHardDisk20
{
    private const byte SyncMark = 0xAA;
    private const byte WriteSyncMark = 0x96;
    private const byte WireBit = 0x80;
    private const int GroupBytes = 7;
    private const int WireGroupBytes = GroupBytes + 1;

    private const byte ReadCommand = 0x00;
    private const byte WriteCommand = 0x01;
    private const byte WriteAndCheckCommand = 0x02;
    private const byte StateCommand = 0x03;
    private const byte FormatCommand = 0x19;
    private const byte VerifyCommand = 0x1A;
    private const byte MoreBlocks = 0x40;
    private const byte AnswerBit = 0x80;
    private const byte NotUnderstood = 0x7F;

    // Bit 7 says so in [1], but the driver in [2] looks at bit 0.
    private const byte Failed = 0x81;

    private const int BlockSize = 512;
    private const int HeaderBytes = 6;
    private const int TagBytes = 20;
    private const int DataStart = HeaderBytes + TagBytes;
    private const int BlockMessageBytes = DataStart + BlockSize + 1;

    private readonly int _cell;
    private readonly int _startDelay;
    private readonly int _accessTime;
    private readonly long _testTime;

    private Line _line = Line.IsNoDrive;
    private Phase _phase;
    private long _workLeft;

    // The message that comes: the bits of a byte, the bytes of a group, and the groups' bytes.
    private readonly List<byte> _message = [];
    private readonly byte[] _group = new byte[WireGroupBytes];
    private int _groupLength;
    private int _bits;
    private int _sinceEdge;
    private bool _isSynced;
    private int _groupsLeft;
    private int _answerGroups;

    // How many bytes are yet to come before the first group: the two counts.
    private int _countsLeft;

    // The answer, as bytes on the line, and the sync byte that goes before it or before the rest of it.
    private byte[] _answer = [];
    private int _answerPosition;

    // Whether any of the answer has gone out: the Macintosh going idle then gives it up.
    private bool _isStarted;
    private bool _isSending;
    private bool _isSyncNext;
    private int _bitsLeft;
    private int _output;
    private int _clocksToBit;

    // The command that has more blocks to go, how many, and the next one.
    private byte _command;
    private int _blocksLeft;
    private uint _block;

    /// <summary>
    ///  Creates the disk, with no blocks: it doesn't answer.
    /// </summary>
    /// <param name="cell">The clocks of a bit on the line, of the IWM's FCLK input.</param>
    internal MacHardDisk20(int cell)
    {
        // A bit takes 2.04 µs. The sync byte comes some 30 µs after the Macintosh asks for it [1].
        _cell = cell;
        _startDelay = cell * 15;
        _accessTime = cell * 490;
        _testTime = cell * 1_470_000L;
    }

    /// <summary>
    ///  Gets or sets the blocks, or null for a disk that isn't there. A new disk doesn't go on with what the last
    ///  one did.
    /// </summary>
    internal IBlockDevice? Blocks
    {
        get;
        set
        {
            field = value;
            Forget();
        }
    }

    /// <summary>
    ///  Gets what is told of each block that is read or written, and whether it is written, or null.
    /// </summary>
    internal Action<uint, bool>? BlockMoved { get; init; }

    /// <summary>
    ///  Gets the SENSE line.
    /// </summary>
    internal bool Sense => _line switch
    {
        Line.IsFloppyDrive => false,
        Line.Reset or Line.HasTwoSides or Line.IsNoDrive => true,
        _ => !IsReady
    };

    // The disk's end of the handshake: it can take a message, or has an answer.
    private bool IsReady => _phase switch
    {
        Phase.Receiving => _groupsLeft != 0 && (_line != Line.Hold || _isSynced),
        Phase.Answering => _line != Line.Hold || _isSending,
        Phase.Testing => _line == Line.Idle,
        _ => false
    };

    /// <summary>
    ///  Sets the lines.
    /// </summary>
    /// <param name="phases">The phases, phase 0 in bit 0.</param>
    /// <param name="enabled">Whether the disk is the one that is enabled: another one doesn't see the phases.</param>
    internal void SetLines(int phases, bool enabled)
    {
        Line line = (Line)(phases & 7);
        if (!enabled || line == _line) { return; }
        _line = line;
        switch (line)
        {
            case Line.Data when _phase == Phase.Receiving:
                _isSynced = false;
                _bits = 0;
                _sinceEdge = 0;
                _groupLength = 0;
                break;
            case Line.Data when _phase == Phase.Answering && !_isSending:
                _isStarted = true;
                _isSending = true;
                _isSyncNext = true;
                _bitsLeft = 0;
                _clocksToBit = _startDelay;
                break;
            case Line.Host when _phase == Phase.Idle:
                BeginMessage();
                break;
            case Line.Idle:
                BecomeIdle();
                break;
            case Line.Reset:
                Forget();
                _phase = Phase.Testing;
                _workLeft = _testTime;
                break;
        }
    }

    /// <summary>
    ///  Sends to the IWM, up to the next flux transition.
    /// </summary>
    /// <param name="clocks">The most clocks, at least one.</param>
    /// <param name="pulse">Whether it stopped at a transition.</param>
    /// <returns>The clocks that passed.</returns>
    internal int Read(int clocks, out bool pulse)
    {
        pulse = false;
        if (!_isSending)
        {
            Wait((ulong)clocks);
            return clocks;
        }

        if (clocks < _clocksToBit)
        {
            _clocksToBit -= clocks;
            return clocks;
        }

        clocks = _clocksToBit;
        _clocksToBit = _cell;
        if (_bitsLeft == 0 && !NextByte()) { return Math.Max(clocks, 1); }
        pulse = (_output & 0x80) != 0;
        _output <<= 1;
        _bitsLeft--;
        return Math.Max(clocks, 1);
    }

    /// <summary>
    ///  Takes what the IWM writes.
    /// </summary>
    /// <param name="clocks">The clocks that pass.</param>
    /// <param name="transition">Whether there is a flux transition at their end.</param>
    internal void Write(int clocks, bool transition)
    {
        Wait((ulong)clocks);
        if (_phase != Phase.Receiving || _line is not (Line.Data or Line.Hold)) { return; }

        // As in the IWM, a transition is a 1, and each cell without one a 0.
        _sinceEdge += clocks;
        while (_sinceEdge >= _cell * 3 / 2)
        {
            _sinceEdge -= _cell;
            Shift(0);
        }

        if (transition)
        {
            _sinceEdge = 0;
            Shift(1);
        }
    }

    /// <summary>
    ///  Lets time pass.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    internal void Wait(ulong clocks)
    {
        if (_phase is not (Phase.Working or Phase.Testing) || _line == Line.Reset) { return; }
        _workLeft -= (long)Math.Min(clocks, long.MaxValue / 2);
        if (_workLeft > 0) { return; }
        if (_phase == Phase.Working) { MakeAnswer(); }
        else if (_line == Line.Host) { BeginMessage(); }
        else { _phase = Phase.Idle; }
    }

    private void BeginMessage()
    {
        _phase = Phase.Receiving;
        _message.Clear();
        _countsLeft = 2;
        _groupsLeft = 1;
    }

    private void Forget()
    {
        _phase = Phase.Idle;
        _isSending = false;
        _blocksLeft = 0;
        _message.Clear();
    }

    // The Macintosh is done with a message, or gives it up.
    private void BecomeIdle()
    {
        switch (_phase)
        {
            case Phase.Receiving when _groupsLeft == 0:
                Work();
                break;
            case Phase.Answered when _blocksLeft != 0 && _command == ReadCommand:
                Work();
                break;
            case Phase.Answered:
                // A write's next block comes with a message of its own.
                _phase = Phase.Idle;
                break;
            case Phase.Receiving:
            case Phase.Answering when _isStarted:
                Forget();
                break;
        }
    }

    private void Work()
    {
        _phase = Phase.Working;
        _workLeft = _accessTime;
    }

    private void Shift(int bit)
    {
        _bits = (_bits << 1) | bit;
        if ((_bits & WireBit) == 0) { return; }
        byte value = (byte)_bits;
        _bits = 0;
        if (_groupsLeft == 0) { return; }
        if (!_isSynced)
        {
            _isSynced = _line == Line.Data && value is SyncMark or WriteSyncMark;
        }
        else if (_countsLeft != 0)
        {
            int count = value & ~WireBit;
            if (_countsLeft-- == 2) { _groupsLeft = Math.Max(count, 1); }
            else { _answerGroups = Math.Max(count, 1); }
        }
        else
        {
            _group[_groupLength++] = value;
            if (_groupLength == WireGroupBytes) { TakeGroup(); }
        }
    }

    private void TakeGroup()
    {
        _groupLength = 0;
        for (int index = 0; index < GroupBytes; index++)
        {
            _message.Add((byte)((_group[index + 1] << 1) | (_group[0] >> index & 1)));
        }

        _groupsLeft--;

        // The Macintosh sends no more groups while it holds; what comes until the next sync byte is only to fill.
        if (_line == Line.Hold) { _isSynced = false; }
    }

    private void MakeAnswer()
    {
        _answer = Encode(_blocksLeft != 0 && _command == ReadCommand ? AnswerRead() : Execute());
        _answerPosition = 0;
        _isStarted = false;
        _phase = Phase.Answering;
    }

    private byte[] Execute()
    {
        ReadOnlySpan<byte> message = [.. _message];
        byte sum = 0;
        foreach (byte value in message) { sum += value; }
        if (sum != 0 || message.Length < GroupBytes)
        {
            _blocksLeft = 0;
            return Header(NotUnderstood, 0, 0, GroupBytes);
        }

        byte command = message[0];
        switch (command)
        {
            case ReadCommand:
                _command = ReadCommand;
                _blocksLeft = message[1];
                _block = Number(message);
                return _blocksLeft == 0 ? Header(ReadCommand | AnswerBit, 0, Failed, GroupBytes) : AnswerRead();
            case WriteCommand or WriteAndCheckCommand when message.Length == BlockMessageBytes:
                _command = command;
                _blocksLeft = message[1];
                _block = Number(message);
                return AnswerWrite(message);
            case WriteCommand | MoreBlocks or WriteAndCheckCommand | MoreBlocks
                when message.Length == BlockMessageBytes
                    && command == (_command | MoreBlocks)
                    && message[1] == _blocksLeft
                    && _blocksLeft != 0:
                return AnswerWrite(message);
            case StateCommand:
                _blocksLeft = 0;
                return Identity();
            case FormatCommand or VerifyCommand:
                _blocksLeft = 0;
                bool isRight = command == VerifyCommand || Format();
                return Header((byte)(command | AnswerBit), message[1], isRight ? (byte)0 : Failed, GroupBytes);
            case > WriteAndCheckCommand and < MoreBlocks:
                // One of the diagnostic commands.
                _blocksLeft = 0;
                return Header((byte)(command | AnswerBit), 0, 0, AnswerBytes);
            default:
                _blocksLeft = 0;
                return Header(NotUnderstood, 0, 0, GroupBytes);
        }
    }

    private static uint Number(ReadOnlySpan<byte> message) =>
        BinaryPrimitives.ReadUInt32BigEndian(message[1..]) & 0xFF_FFFF;

    private byte[] AnswerRead()
    {
        bool isRight = Blocks is { } blocks && _block < blocks.BlockCount;
        byte[] answer = Header(
            ReadCommand | AnswerBit,
            (byte)_blocksLeft,
            isRight ? (byte)0 : Failed,
            BlockMessageBytes);

        if (isRight)
        {
            Blocks?.ReadBlock(_block, answer.AsSpan(DataStart, BlockSize));
            BlockMoved?.Invoke(_block, arg2: false);
        }

        CountBlock(isRight);
        return answer;
    }

    private byte[] AnswerWrite(ReadOnlySpan<byte> message)
    {
        int count = _blocksLeft;
        bool isRight = count != 0 && Blocks is { IsReadOnly: false } blocks && _block < blocks.BlockCount;
        if (isRight)
        {
            Blocks?.WriteBlock(_block, message.Slice(DataStart, BlockSize));
            BlockMoved?.Invoke(_block, arg2: true);
        }

        CountBlock(isRight);
        return Header((byte)(_command | AnswerBit), (byte)count, isRight ? (byte)0 : Failed, GroupBytes);
    }

    // A block that fails ends the command.
    private void CountBlock(bool isRight)
    {
        _block++;
        _blocksLeft = isRight ? _blocksLeft - 1 : 0;
    }

    private bool Format()
    {
        if (Blocks is not { IsReadOnly: false } blocks) { return false; }
        byte[] empty = new byte[BlockSize];
        for (uint block = 0; block < blocks.BlockCount; block++) { blocks.WriteBlock(block, empty); }
        return true;
    }

    // As many as the Macintosh asks for.
    private int AnswerBytes => Math.Min(BlockMessageBytes, _answerGroups * GroupBytes);

    // What the disk is: its kind and maker, what it can do, its size, and its icon and the icon's mask.
    private byte[] Identity()
    {
        const byte Mountable = 0x80;
        const byte Readable = 0x40;
        const byte Writable = 0x20;
        const byte Protected = 0x08;
        const byte HasIcon = 0x04;
        const byte DiskInPlace = 0x02;
        const int IconStart = 64;

        byte[] answer = Header(StateCommand | AnswerBit, 0, 0, AnswerBytes);
        Span<byte> identity = new byte[BlockMessageBytes - HeaderBytes];
        const ushort Kind = 1;
        const ushort Apple = 1;
        BinaryPrimitives.WriteUInt16BigEndian(identity, Kind);
        BinaryPrimitives.WriteUInt16BigEndian(identity[2..], Apple);
        BinaryPrimitives.WriteUInt32BigEndian(identity[4..], Blocks?.BlockCount ?? 0);
        bool isProtected = Blocks is not { IsReadOnly: false };
        identity[4] = (byte)(Mountable | Readable | HasIcon | DiskInPlace | (isProtected ? Protected : Writable));
        DrawIcon(identity[IconStart..]);
        identity[..(answer.Length - HeaderBytes - 1)].CopyTo(answer.AsSpan(HeaderBytes));
        return answer;
    }

    // The box, flat and wide, with its light, and then the box filled, 32 by 32 dots each.
    private static void DrawIcon(Span<byte> icon)
    {
        const int Rows = 32;
        const int Top = 11;
        const int Bottom = 22;
        const int LightRow = 18;
        for (int row = Top; row <= Bottom; row++)
        {
            uint line = row switch
            {
                Top or Bottom => 0x7FFF_FFFE,
                LightRow => 0x9800_0001,
                _ => 0x8000_0001
            };

            BinaryPrimitives.WriteUInt32BigEndian(icon[(row * 4)..], line);
            uint filled = row is Top or Bottom ? 0x7FFF_FFFE : 0xFFFF_FFFF;
            BinaryPrimitives.WriteUInt32BigEndian(icon[((Rows + row) * 4)..], filled);
        }
    }

    private static byte[] Header(byte command, byte count, byte status, int length)
    {
        byte[] answer = new byte[length];
        answer[0] = command;
        answer[1] = count;
        answer[2] = status;
        return answer;
    }

    // Sets the sum, and makes the bytes for the line, each group's lowest bits last.
    private static byte[] Encode(byte[] answer)
    {
        byte sum = 0;
        foreach (byte value in answer) { sum += value; }
        answer[^1] = (byte)-sum;
        byte[] wire = new byte[answer.Length / GroupBytes * WireGroupBytes];
        for (int index = 0; index < answer.Length; index++)
        {
            int group = index / GroupBytes * WireGroupBytes;
            int place = index % GroupBytes;
            wire[group + place] = (byte)(WireBit | (answer[index] >> 1));
            wire[group + GroupBytes] |= (byte)(WireBit | ((answer[index] & 1) << place));
        }

        return wire;
    }

    // Goes on with the next byte of the answer, unless it ends or the Macintosh holds it at the end of a group.
    private bool NextByte()
    {
        if (_isSyncNext)
        {
            _isSyncNext = false;
            _output = SyncMark;
            _bitsLeft = 8;
            return true;
        }

        if (_answerPosition == _answer.Length)
        {
            _isSending = false;
            _phase = Phase.Answered;
            return false;
        }

        if (_line != Line.Data && _answerPosition % WireGroupBytes == 0)
        {
            _isSending = false;
            return false;
        }

        _output = _answer[_answerPosition++];
        _bitsLeft = 8;
        return true;
    }
}
