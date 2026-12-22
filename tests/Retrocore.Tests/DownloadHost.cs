// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The host at the other end of <c>DLOAD</c>'s line, with one BASIC program in text.
/// </summary>
/// <remarks>
///  <para>
///   The protocol is the one <c>ExtendedBasic.asm</c> describes for the CoCo. The machine sends <c>$8A</c> and a name, or
///   <c>$97</c> and a block's number; the host echoes the first byte, acknowledges the rest and its checksum with
///   <c>$C8</c>, and answers with the file's type or a block of 128 bytes, and a checksum.
///  </para>
/// </remarks>
internal sealed class DownloadHost
{
    private const int NameRequest = 0x8A;
    private const int BlockSize = 128;

    private readonly DragonSerialPort _port;
    private readonly byte[] _file;
    private readonly List<byte> _request = [];

    /// <summary>
    ///  Connects the host.
    /// </summary>
    /// <param name="port">The machine's port.</param>
    /// <param name="file">The program's text.</param>
    internal DownloadHost(DragonSerialPort port, byte[] file)
    {
        _port = port;
        _file = file;
        port.Transmitted = Take;
    }

    /// <summary>
    ///  Gets the file name the machine last asked for, padded with spaces.
    /// </summary>
    internal string? Asked { get; private set; }

    private void Take(byte value)
    {
        _request.Add(value);
        if (_request.Count == 1)
        {
            Answer(value);
            return;
        }

        bool name = _request[0] == NameRequest;
        if (_request.Count < (name ? 10 : 4)) { return; }
        byte[] body = [.. _request.Skip(1).SkipLast(1)];
        _request.Clear();
        Checksum(body).Should().Be(value, "the machine sends its checksum");
        if (name)
        {
            // A BASIC program, in text.
            Asked = Encoding.ASCII.GetString(body);
            Answer(0xC8, 0x00, 0xFF, 0xFF);
            return;
        }

        int start = BlockSize * ((body[0] << 7) | body[1]);
        byte[] rest = start < _file.Length ? _file[start..] : [];
        byte count = (byte)Math.Min(rest.Length, BlockSize);
        byte[] block = [count, .. rest.Take(count), .. new byte[BlockSize - count]];
        Answer([0xC8, .. block, Checksum(block)]);
    }

    private static byte Checksum(byte[] bytes) => bytes.Aggregate((byte)0, (sum, next) => (byte)(sum ^ next));

    private void Answer(params byte[] bytes) => _port.Sender.Send(bytes);
}
