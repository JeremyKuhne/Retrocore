// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Tests;

/// <summary>
///  A server on a LocalTalk cable that a Macintosh Classic can start from: it answers the question for its name, and
///  sends its startup blocks and a program, as <c>SeRom.AppleTalkStart.asm</c> has the exchange.
/// </summary>
internal sealed class MacTestBootServer
{
    /// <summary>
    ///  How many bytes a block of the program has.
    /// </summary>
    public const int BlockBytes = 512;

    private const byte Node = 0x80;
    private const byte Socket = 72;
    private const byte ShortDatagram = 1;
    private const byte Names = 2;
    private const byte Start = 10;
    private const int Data = 8;
    private const byte Image = 7;

    private readonly MacTestLocalTalk _end;
    private readonly byte[] _program;

    /// <summary>
    ///  Connects the server to a cable.
    /// </summary>
    /// <param name="cable">All ends of the cable.</param>
    /// <param name="program">The program, of whole blocks.</param>
    public MacTestBootServer(List<MacTestLocalTalk> cable, byte[] program)
    {
        _end = new(cable);
        _program = program;
        cable.Add(_end);
    }

    /// <summary>
    ///  Gets how many blocks of the program the server has sent.
    /// </summary>
    public int BlocksSent { get; private set; }

    /// <summary>
    ///  Answers what has come.
    /// </summary>
    public void Serve()
    {
        while (_end.Receive() is { } frame)
        {
            if (frame.Length <= Data || frame[2] != ShortDatagram) { continue; }
            ReadOnlySpan<byte> data = frame.AsSpan(Data);
            if (frame[7] == Names && data[0] >> 4 == 2) { AnswerLookup(data); }
            else if (frame[7] == Start && data[0] == 1) { AnswerRequest(frame); }
            else if (frame[7] == Start && data[0] == 3) { SendBlocks(frame); }
        }
    }

    // The question's address, where the answer goes, and then the name, its type and its zone.
    private void AnswerLookup(ReadOnlySpan<byte> data)
    {
        ReadOnlySpan<byte> name = data[7..];
        ReadOnlySpan<byte> type = name[(1 + name[0])..];
        if (!type[1..(1 + type[0])].SequenceEqual("BootServer"u8)) { return; }
        Send(data[4], data[5], Names, [0x31, data[1], 0, 0, Node, Socket, 1, .. name]);
    }

    private void AnswerRequest(byte[] frame)
    {
        // A <ServerReply>: system 1, the request's ticks, the blocks' size, the program's number and its blocks. The
        // startup blocks are BRA to itself, for a version of $44.
        byte[] reply = new byte[586];
        ((byte[])[2, 1, 0, 1, .. frame.AsSpan(Data + 4, 4), BlockBytes >> 8, 0, 0, Image]).CopyTo(reply, 0);
        BinaryPrimitives.WriteInt32BigEndian(reply.AsSpan(14), _program.Length / BlockBytes);
        ((byte[])[0x4C, 0x4B, 0x60, 0xFE, 0, 0, 0x44]).CopyTo(reply, 0x9E);
        Send(frame[1], frame[6], Start, reply);
    }

    private void SendBlocks(byte[] frame)
    {
        ReadOnlySpan<byte> wanted = frame.AsSpan(Data + 8);
        for (int block = 0; block < Math.Min(wanted.Length * 8, _program.Length / BlockBytes); block++)
        {
            if ((wanted[block / 8] >> (block & 7) & 1) == 0) { continue; }
            byte[] data = [4, 1, 0, Image, 0, (byte)block, .. _program.AsSpan(block * BlockBytes, BlockBytes)];
            Send(frame[1], frame[6], Start, data);
            BlocksSent++;
        }
    }

    // Sends a datagram with a short header.
    private void Send(byte node, byte socket, byte type, ReadOnlySpan<byte> data)
    {
        int length = data.Length + 5;
        _end.Send([node, Node, ShortDatagram, (byte)(length >> 8), (byte)length, socket, Socket, type, .. data]);
    }
}
