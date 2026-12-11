// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips.Tpdd;
using Retrocore.Media.Tpdd;

namespace Retrocore.Tests;

/// <summary>
///  A <see cref="TpddDrive"/> on a test's end of the line: what the test sends, and what the drive answers.
/// </summary>
internal sealed class TpddHarness
{
    private readonly List<byte> _output = [];

    /// <summary>
    ///  Puts a volume in a new drive.
    /// </summary>
    /// <param name="volume">The disk or folder.</param>
    public TpddHarness(TpddVolume volume)
    {
        Drive = new() { Output = _output.Add };
        Drive.Insert(volume);
    }

    /// <summary>
    ///  Gets the drive.
    /// </summary>
    public TpddDrive Drive { get; }

    /// <summary>
    ///  Sends bytes to the drive.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>What the drive sent back.</returns>
    public byte[] Send(byte[] bytes)
    {
        _output.Clear();
        foreach (byte b in bytes) { Drive.Receive(b); }
        return [.. _output];
    }

    /// <summary>
    ///  Sends an operation mode request: <c>ZZ</c>, the format, the length, the data and the checksum.
    /// </summary>
    /// <param name="format">The request's format.</param>
    /// <param name="data">Its data.</param>
    /// <returns>What the drive sent back.</returns>
    public byte[] Request(byte format, byte[] data)
    {
        byte sum = (byte)(format + data.Length);
        foreach (byte b in data) { sum += b; }
        return Send([.. "ZZ"u8, format, (byte)data.Length, .. data, (byte)~sum]);
    }

    /// <summary>
    ///  Sends an FDC-emulation mode command and its carriage return.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <returns>What the drive sent back, as text.</returns>
    public string Line(string command) => Encoding.ASCII.GetString(Send([.. Encoding.ASCII.GetBytes(command), 0x0D]));
}
