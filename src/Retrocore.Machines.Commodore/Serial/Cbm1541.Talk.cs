// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Media.Commodore;

namespace Retrocore.Machines.Commodore.Serial;

/// <content>
///  What the DOS has left to send of a file it is the talker for, read from the disk without running the drive. The
///  DOS's variables and how it chains a file's blocks are as its source has them (<c>Roms/Serial/Dos1541.asm</c>).
/// </content>
public sealed partial class Cbm1541
{
    // The DOS's variables, by the names its source gives them (Dos1541.Equates.asm).
    private const int JobHeaders = 0x06;
    private const int DiskId = 0x12;
    private const int DriveStatus = 0x20;
    private const int Listening = 0x79;
    private const int Talking = 0x7A;
    private const int AtnMode = 0x7D;
    private const int Channel = 0x82;
    private const int SecondaryAddress = 0x83;
    private const int BufferPositions = 0x99;
    private const int ChannelBuffer = 0xA7;
    private const int ChannelSecondBuffer = 0xAE;
    private const int ChannelFileType = 0xEC;
    private const int ChannelStatus = 0xF2;
    private const int ChannelByte = 0x23E;
    private const int ListingActive = 0x254;
    private const int Buffers = 0x300;

    private const int ChannelCount = 6;
    private const int DataBuffers = 5;
    private const int ProgramType = 2;

    // ChannelStatus: ready to talk, with more bytes after this one.
    private const byte ReadyWithMore = 0x88;

    // DriveStatus: on, and running out its time before it stops.
    private const byte MotorStopping = 0x30;

    // VIA 1's port B output that pulls CLK.
    private const byte PullsClock = 0x08;

    private const int SectorSize = 256;

    // The DOS chips whose variables and talker are the ones above: 325302-01 at $C000, and at $E000 the 1541's
    // 901229-01, -02, -03, -05 and -06 and the 1540's 325303-01. A fast loader's replacement has its own.
    private const string LowDos = "6FA7B07AFF92DA66B0A28A52BB3C82FFE310AB0FAD2CC473B40137A8D299C7E5";

    private static readonly string[] s_highDos =
    [
        "1B216F85C6FDD91B91BFD256AFFD9661D79FA411441A57D728D113ECF5B5451B",
        "765212AD9B8C44E9304C67536A9256A9D938DC65BCB0C10D2EAEEF15716AB67E",
        "D1E08432D9256124F812D1DA93E199E1A50EAEE42CA1E40731492AF47E3D5961",
        "F973FE75AA79EFC863A2F24E3BF7A90DBA802A2049A32283182C2924A3D45935",
        "9C2AE82314E1D32E4E22018EECE9EF1BB22114AB3A83DE4D1F725C98D4A2EFC0",
        "0A12C0379EE74DA83B0BC63CD3B9FF9A112446231B48090CFDA1A61EFA24E3EF"
    ];

    private bool? _hasCommodoreDos;

    /// <summary>
    ///  Gets whether the ROMs are Commodore's, whose variables <see cref="RestOfFile"/> reads.
    /// </summary>
    internal bool HasCommodoreDos => _hasCommodoreDos ??=
        Convert.ToHexString(SHA256.HashData(_rom.AsSpan(0, 0x2000))) == LowDos
            && s_highDos.Contains(Convert.ToHexString(SHA256.HashData(_rom.AsSpan(0x2000))));

    /// <summary>
    ///  Gets whether the DOS is the bus's talker, from TALK to UNTALK.
    /// </summary>
    internal bool IsTalking => _ram[Talking] != 0;

    /// <summary>
    ///  Gets whether the DOS has nothing to do on the disk, and the motor is only running on before it stops.
    /// </summary>
    internal bool IsMotorStopping => _ram[DriveStatus] == MotorStopping;

    /// <summary>
    ///  Gets whether the DOS has a file's next byte ready and waits for the listener to let go of DATA to send it,
    ///  with more bytes after it and the place of the next one known: not while the byte is the last of a block, whose
    ///  buffer the DOS has then left. It holds only while the listener waits for a byte, before it lets go of DATA.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The talker lets go of CLK once it has the byte, and pulls it again as soon as DATA is let go; so with CLK let
    ///   go and DATA held, none of the byte has been sent.
    ///  </para>
    /// </remarks>
    internal bool IsWaitingToSend =>
        IsTalking
            && _ram[Listening] == 0
            && _ram[AtnMode] == 0
            && (_busDrive & PullsClock) == 0
            && (_lines & (SerialLines.Data | SerialLines.Atn)) == SerialLines.Data
            && _ram[Channel] < ChannelCount
            && _ram[ChannelStatus + _ram[Channel]] == ReadyWithMore
            && (ActiveBuffer >= DataBuffers || _ram[BufferPositions + (ActiveBuffer * 2)] >= 3);

    // The buffer the channel's bytes come from. Bit 7 is set for the channel's buffer that isn't in use, and for none.
    private int ActiveBuffer
    {
        get
        {
            int channel = _ram[Channel];
            int buffer = _ram[ChannelBuffer + channel];
            return buffer < DataBuffers ? buffer : _ram[ChannelSecondBuffer + channel];
        }
    }

    /// <summary>
    ///  Reads the bytes the DOS has left to send of the program file it talks from on secondary address 0, the one it
    ///  has ready first, from its buffer and then the disk. Nothing in the drive changes.
    /// </summary>
    /// <returns>
    ///  The bytes, or null if the DOS isn't sending such a file, or the disk has a block of it that the DOS could not
    ///  read, or not surely.
    /// </returns>
    internal byte[]? RestOfFile()
    {
        int channel = _ram[Channel];
        if (!HasCommodoreDos
            || !IsWaitingToSend
            || _processor.Registers.ProgramCounter < 0xC000
            || _ram[SecondaryAddress] != 0
            || _ram[ListingActive] != 0
            || ((_ram[ChannelFileType + channel] >> 1) & 7) != ProgramType
            || _mount != Drive.MountGeneration
            || _blocked > 0
            || Drive.Disk is not { } disk)
        {
            return null;
        }

        int buffer = ActiveBuffer;
        if (buffer >= DataBuffers) { return null; }

        // The buffer must be a block of this disk, as it is now: one the DOS or a program made itself is not.
        Dictionary<int, byte[]?[]> tracks = [];
        ReadOnlySpan<byte> block = _ram.AsSpan(Buffers + (buffer * SectorSize), SectorSize);
        int position = _ram[BufferPositions + (buffer * 2)];
        byte ready = _ram[ChannelByte + channel];
        if (position < 3
            || block[position - 1] != ready
            || Sector(_ram[JobHeaders + (buffer * 2)], _ram[JobHeaders + (buffer * 2) + 1]) is not { } original
            || !block.SequenceEqual(original))
        {
            return null;
        }

        // Each block starts with the track and sector of the next, or 0 and the place of its last byte.
        List<byte> rest = [ready];
        HashSet<(int, int)> seen = [];
        while (true)
        {
            int next = block[0];
            int last = next == 0 ? block[1] : SectorSize - 1;
            if (last < position) { return null; }
            rest.AddRange(block[position..(last + 1)]);
            if (next == 0) { return [.. rest]; }
            if (!seen.Add((next, block[1])) || Sector(next, block[1]) is not { } following) { return null; }
            block = following;
            position = 2;
        }

        byte[]? Sector(int track, int sector)
        {
            if (track is < 1 or > GcrLayout.Tracks || sector >= GcrLayout.SectorsOn(track)) { return null; }
            int place = (track - 1) * 2;

            // The DOS sets the density by the track's number, so it can't read one written at another.
            if (disk.Zone(place) != GcrLayout.Zone(track)) { return null; }
            if (!tracks.TryGetValue(track, out byte[]?[]? sectors))
            {
                sectors = GcrLayout.ReadSectors(
                    disk.Track(place),
                    disk.BitCount(place),
                    track,
                    GcrLayout.SectorsOn(track),
                    _ram.AsSpan(DiskId, 2));

                tracks[track] = sectors;
            }

            return sectors[sector];
        }
    }
}
