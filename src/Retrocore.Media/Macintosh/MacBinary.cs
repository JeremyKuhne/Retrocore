// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  MacBinary II, which keeps a Macintosh file's two forks and what the Finder knows of it in one file.
/// </summary>
/// <remarks>
///  <para>
///   A header of 128 bytes has the name, the Finder's information, the forks' lengths, the times and a checksum. The data
///   fork follows, then the resource fork, each filled with zeros to a multiple of 128 bytes.
///  </para>
/// </remarks>
internal static class MacBinary
{
    private const int HeaderSize = 128;
    private const int LongestName = 63;
    private const byte Version = 129;

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="file">The file, whose forks both read.</param>
    /// <returns>The MacBinary file.</returns>
    /// <exception cref="InvalidDataException">The two forks are too long for one array.</exception>
    public static byte[] Write(MacFile file)
    {
        if (HeaderSize + ((file.Data.Length + HeaderSize) + (file.Resources.Length + HeaderSize)) > Array.MaxLength)
        {
            throw new InvalidDataException($"'{file.Name}' is too long for a MacBinary file here.");
        }

        byte[] data = file.Data.Contents?.Invoke() ?? [];
        byte[] resources = file.Resources.Contents?.Invoke() ?? [];
        byte[] result = new byte[HeaderSize + Filled(data.Length) + Filled(resources.Length)];
        Span<byte> header = result.AsSpan(0, HeaderSize);
        ReadOnlySpan<byte> finder = file.FinderInfo.Span;
        ReadOnlySpan<byte> name = file.NameCodes.Span[..Math.Min(file.NameCodes.Length, LongestName)];
        header[1] = (byte)name.Length;
        name.CopyTo(header[2..]);

        // The type and the creator, then the flags' high byte, with the low one near the end; the icon's place and window.
        finder[..9].CopyTo(header[65..]);
        finder[10..16].CopyTo(header[75..]);
        header[101] = finder[9];
        header[81] = file.Locked ? (byte)1 : (byte)0;
        BinaryPrimitives.WriteInt32BigEndian(header[83..], data.Length);
        BinaryPrimitives.WriteInt32BigEndian(header[87..], resources.Length);
        BinaryPrimitives.WriteUInt32BigEndian(header[91..], file.Created);
        BinaryPrimitives.WriteUInt32BigEndian(header[95..], file.Modified);
        header[122] = Version;
        header[123] = Version;
        BinaryPrimitives.WriteUInt16BigEndian(header[124..], Checksum(header[..124]));
        data.CopyTo(result, HeaderSize);
        resources.CopyTo(result, HeaderSize + Filled(data.Length));
        return result;
    }

    private static int Filled(int length) => (length + HeaderSize - 1) / HeaderSize * HeaderSize;

    // The CRC of XMODEM: x^16 + x^12 + x^5 + 1, from zero.
    private static ushort Checksum(ReadOnlySpan<byte> bytes)
    {
        int crc = 0;
        foreach (byte value in bytes)
        {
            crc ^= value << 8;
            for (int bit = 0; bit < 8; bit++) { crc = (crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1; }
        }

        return (ushort)crc;
    }
}
