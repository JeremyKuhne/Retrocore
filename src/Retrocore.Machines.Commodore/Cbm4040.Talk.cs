// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Media.Commodore;

namespace Retrocore.Machines.Commodore;

/// <content>
///  What the 4040's DOS has left to send of a file it is the talker for, read from the disk without running the drive.
///  The DOS's variables and how it chains a file's blocks are as its source has them
///  (<c>Roms/Ieee488/Dos4040.asm</c>).
/// </content>
public sealed partial class Cbm4040
{
    // The DOS's variables, by the names its source gives them (Dos4040.Equates.asm).
    private const ushort JobQueue = 0x1003;
    private const ushort JobHeaders = 0x1021;
    private const byte Listening = 0x0E;
    private const byte Talking = 0x0F;
    private const byte Channel = 0x15;
    private const byte SecondaryAddress = 0x16;
    private const byte BufferPositions = 0x29;
    private const byte ChannelBuffer = 0x49;
    private const byte ChannelSecondBuffer = 0x51;
    private const byte ChannelFileType = 0x90;
    private const byte ChannelStatus = 0x98;
    private const byte ChannelByte = 0xB5;
    private const ushort ListingActive = 0x4346;
    private const ushort LastJobs = 0x434E;

    private const int ChannelCount = 8;
    private const int JobCount = 15;
    private const int ProgramType = 2;

    // ChannelStatus: ready to talk, with more bytes after this one.
    private const byte ReadyWithMore = 0x88;

    // DOS 2.0's two revisions, 901468-11 to -13 and -14 to -16.
    private const string Revision1 = "168A3044E4BAE738DEE90D1648D6F601B1B7F04315799F3325A409206B12E8AF";
    private const string Revision2 = "7B5C98F884012173E2C4450B7DD5BDE45CF5A63920119F1FFC98E6B29371C2E4";

    // The loop in which Ieee::Talk waits for every listener to be ready, and its two instructions' bytes.
    private const ushort Revision1Wait = 0xD66C;
    private const ushort Revision2Wait = 0xD66B;
    private const int WaitLength = 5;

    private ushort? _talkerWait;

    // The buffers' places, by their numbers (BufferPages).
    private static ReadOnlySpan<byte> BufferPages =>
        [0x11, 0x12, 0x13, 0x20, 0x21, 0x22, 0x23, 0x30, 0x31, 0x32, 0x33, 0x40];

    // Where the DOS waits to send a byte, or 0 for a DOS that isn't one of the two whose variables are the ones above.
    private ushort TalkerWait => _talkerWait ??= Convert.ToHexString(SHA256.HashData(_dos)) switch
    {
        Revision1 => Revision1Wait,
        Revision2 => Revision2Wait,
        _ => 0
    };

    /// <summary>
    ///  Gets whether the ROMs are DOS 2.0, whose variables <see cref="RestOfFile"/> reads.
    /// </summary>
    internal bool HasDos2 => TalkerWait != 0;

    /// <summary>
    ///  Gets whether the DOS is the bus's talker, from TALK to UNTALK.
    /// </summary>
    internal bool IsTalking => HasDos2 && DosBus.Peek(Talking) != 0;

    /// <summary>
    ///  Gets whether the controller has a job from the DOS. Without one, a motor is only running on before it stops.
    /// </summary>
    internal bool HasJob
    {
        get
        {
            for (int job = 0; job < JobCount; job++)
            {
                if ((DosBus.Peek((ushort)(JobQueue + job)) & 0x80) != 0) { return true; }
            }

            return false;
        }
    }

    /// <summary>
    ///  Gets the drive a program is sent from, or null if the DOS isn't sending one on secondary address 0.
    /// </summary>
    internal CommodoreFloppyDrive? Sending
    {
        get
        {
            if (!IsTalking
                || DosBus.Peek(Listening) != 0
                || DosBus.Peek(SecondaryAddress) != 0
                || DosBus.Peek(ListingActive) != 0
                || DosBus.Peek(Channel) >= ChannelCount
                || ActiveBuffer >= BufferPages.Length)
            {
                return null;
            }

            return (DosBus.Peek((ushort)(LastJobs + ActiveBuffer)) & 1) == 0 ? Drive0 : Drive1;
        }
    }

    // The buffer the channel's bytes come from. Bit 7 is set for the channel's buffer that isn't in use, and for none.
    private int ActiveBuffer
    {
        get
        {
            byte channel = DosBus.Peek(Channel);
            byte buffer = DosBus.Peek((ushort)(ChannelBuffer + channel));
            return buffer < 0x80 ? buffer : DosBus.Peek((ushort)(ChannelSecondBuffer + channel));
        }
    }

    /// <summary>
    ///  Gets whether the DOS waits for the PET to be ready for a file's next byte, none of which it has sent, with more
    ///  bytes after it and no read under way: not while the byte is the last of a block, whose buffer the DOS has then
    ///  left.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The DOS reads each block while it sends the one before. Revision 1 clears a buffer's job when it next hands the
    ///   buffer out, without waiting for it, so a file closed early must not leave a job running.
    ///  </para>
    /// </remarks>
    internal bool IsWaitingToSend
    {
        get
        {
            int counter = DosProcessor.Registers.ProgramCounter;
            return Sending is not null
                && counter >= TalkerWait
                && counter < TalkerWait + WaitLength
                && !HasJob
                && DosBus.Peek((ushort)(ChannelStatus + DosBus.Peek(Channel))) == ReadyWithMore
                && DosBus.Peek((ushort)(BufferPositions + (ActiveBuffer * 2))) >= 3;
        }
    }

    /// <summary>
    ///  Reads the bytes the DOS has left to send of the program file it talks from on secondary address 0, the one it
    ///  has ready first, from its buffer and then the disk. Nothing in the drive changes.
    /// </summary>
    /// <returns>
    ///  The bytes, or null if the DOS isn't waiting to send one of such a file (<see cref="IsWaitingToSend"/>), or the
    ///  disk has a block of it that the DOS could not read, or not surely.
    /// </returns>
    internal byte[]? RestOfFile()
    {
        byte channel = DosBus.Peek(Channel);
        if (!IsWaitingToSend
            || ((DosBus.Peek((ushort)(ChannelFileType + channel)) >> 1) & 7) != ProgramType
            || Sending?.Disk is not { } disk)
        {
            return null;
        }

        int buffer = ActiveBuffer;
        ushort header = (ushort)(JobHeaders + (buffer * 8));
        Span<byte> block = stackalloc byte[GcrLayout.SectorSize];
        for (int i = 0; i < block.Length; i++) { block[i] = DosBus.Peek((ushort)((BufferPages[buffer] << 8) + i)); }
        return DiskFileChain.Rest(
            disk,
            [DosBus.Peek(header), DosBus.Peek((ushort)(header + 1))],
            block,
            track: DosBus.Peek((ushort)(header + 2)),
            sector: DosBus.Peek((ushort)(header + 3)),
            position: DosBus.Peek((ushort)(BufferPositions + (buffer * 2))),
            ready: DosBus.Peek((ushort)(ChannelByte + channel)));
    }
}
