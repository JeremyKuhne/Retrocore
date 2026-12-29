// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A Macintosh file outside its disk, in MacBinary II, which keeps its two forks and what the Finder knows of it in one
///  file.
/// </summary>
/// <remarks>
///  <para>
///   A header of 128 bytes has the name, the Finder's information, the forks' lengths, the times and a checksum. The data
///   fork follows, then the resource fork, each filled with zeros to a multiple of 128 bytes.
///  </para>
/// </remarks>
/// <param name="Name">The file's name, with a <c>:</c> for each <c>/</c>, as a volume's paths have it.</param>
/// <param name="Contents">Its data fork.</param>
/// <param name="IsLocked">Whether it is locked.</param>
/// <param name="Attributes">The rest of it, or null for a local file that has only contents.</param>
public sealed record MacBinaryFile(string Name, byte[] Contents, bool IsLocked, MacFileAttributes? Attributes)
{
    private const int HeaderSize = 128;
    private const int LongestName = 63;
    private const byte Version = 129;

    // The Finder's flags that say what it did with the file on its disk: on the desktop, its own, seen, changed and
    // busy, by Macintosh Technical Note 40.
    private const int FindersOwnFlags = 0x0703;

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="file">The file, whose forks both read.</param>
    /// <returns>The MacBinary file.</returns>
    /// <exception cref="InvalidDataException">The two forks are too long for one array.</exception>
    internal static byte[] Write(MacFile file)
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

        // A damaged directory can have a file with no name, which a MacBinary file needs.
        ReadOnlySpan<byte> name = file.NameCodes.IsEmpty ? "(no name)"u8 : file.NameCodes.Span[..Math.Min(file.NameCodes.Length, LongestName)];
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

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="bytes">The bytes, which may be a MacBinary file or not.</param>
    /// <returns>
    ///  The file, with what the Finder it was on knew of its place left out; or null when the bytes aren't a MacBinary II file, or a first version's, which has no checksum but has zeros where
    ///  the second's more is, and a fork or a type.
    /// </returns>
    public static MacBinaryFile? Read(ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length < HeaderSize) { return null; }
        ReadOnlySpan<byte> header = bytes[..HeaderSize];
        if (header[0] != 0 || header[74] != 0 || header[82] != 0 || header[1] is 0 or > LongestName) { return null; }
        bool isSecond = BinaryPrimitives.ReadUInt16BigEndian(header[124..]) == Checksum(header[..124]);
        if (!isSecond && header[99..].ContainsAnyExcept((byte)0)) { return null; }
        long data = BinaryPrimitives.ReadUInt32BigEndian(header[83..]);
        long resources = BinaryPrimitives.ReadUInt32BigEndian(header[87..]);
        long first = HeaderSize + (isSecond ? Filled(BinaryPrimitives.ReadUInt16BigEndian(header[120..])) : 0);
        if (first + data > bytes.Length) { return null; }

        // The last fork's zeros may be left out.
        long second = resources == 0 ? first + data : first + ((data + HeaderSize - 1) / HeaderSize * HeaderSize);
        if (second + resources > bytes.Length) { return null; }

        // Without a checksum, the lengths have to be the file's own, and one with neither fork has a type.
        if (!isSecond && data + resources == 0 && !header[65..73].ContainsAnyExcept((byte)0)) { return null; }
        if (!isSecond && bytes.Length > Filled((int)(second + resources))) { return null; }
        byte[] finder = new byte[16];
        header[65..74].CopyTo(finder);
        finder[9] = header[101];
        BinaryPrimitives.WriteUInt16BigEndian(
            finder.AsSpan(8),
            (ushort)(BinaryPrimitives.ReadUInt16BigEndian(finder.AsSpan(8)) & ~FindersOwnFlags));

        return new(
            MacText.ReadString(header[1..], LongestName).Replace('/', ':'),
            bytes.Slice((int)first, (int)data).ToArray(),
            (header[81] & 1) != 0,
            new(
                finder,
                bytes.Slice((int)second, (int)resources).ToArray(),
                BinaryPrimitives.ReadUInt32BigEndian(header[91..]),
                BinaryPrimitives.ReadUInt32BigEndian(header[95..])));
    }

    /// <summary>
    ///  Takes a local file, which is one of these or has only contents.
    /// </summary>
    /// <param name="name">Its name, without its folder.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The file, with its own name.</returns>
    public static MacBinaryFile FromLocal(string name, byte[] contents)
    {
        ArgumentNullException.ThrowIfNull(name);
        ArgumentNullException.ThrowIfNull(contents);
        return Read(contents) ?? new(NameOfLocal(name), contents, IsLocked: false, Attributes: null);
    }

    /// <summary>
    ///  Gives the name on a Macintosh volume of a local file or folder.
    /// </summary>
    /// <param name="name">The local name.</param>
    /// <returns>The name that a copy's was made of, with <c>:</c> for each <c>/</c>.</returns>
    public static string NameOfLocal(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        return HostFile.OriginalName(name).Replace('/', ':');
    }

    /// <summary>
    ///  Takes a file of a volume.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="path">The file's path.</param>
    /// <returns>
    ///  The file, as a copy of it has it, or null when the volume is not a Macintosh's and the file not one of GS/OS's
    ///  extended ones, on a disk or in a ShrinkIt archive.
    /// </returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The file doesn't read.</exception>
    public static MacBinaryFile? From(IMediaVolume volume, string path)
    {
        ArgumentNullException.ThrowIfNull(volume);
        if (volume is ProDosVolume proDos)
        {
            return proDos.Whole(path) is { } extended && Read(extended) is { Attributes: { } attributes } file
                ? file with { Attributes = proDos.FinderInfo(path, attributes) }
                : null;
        }

        if (volume is FlatVolume flat) { return flat.Whole(path); }
        return volume is MacVolume macintosh ? Read(macintosh.Whole(path)) : null;
    }

    /// <summary>
    ///  Gets whether a volume takes the file with both its forks: a Macintosh's any, and a ProDOS one those that say which
    ///  of its own types they are.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <returns>Whether it does.</returns>
    public bool IsFor(IMediaVolume volume)
    {
        ArgumentNullException.ThrowIfNull(volume);
        if (volume is MacVolume) { return true; }
        return volume is ProDosVolume { FileSystem: "ProDOS" }
            && Attributes is { } given
            && (given.ProDosType is not null || ProDosFinderInfo.Read(given.FinderInfo.Span) is not null);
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
