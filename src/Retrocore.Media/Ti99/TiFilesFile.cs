// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Ti99;

/// <summary>
///  A file of the TI-99/4A outside its disk, in the TIFILES form that its communication programs and today's tools keep one.
/// </summary>
/// <remarks>
///  <para>
///   As <see href="https://ninerpedia.org/wiki/TIFILE_format">Ninerpedia</see> has it: a header of 128 bytes with what the
///   file's descriptor record says of it, and then its sectors.
///  </para>
/// </remarks>
/// <param name="Name">The file's name, or an empty string when the header has none.</param>
/// <param name="Type">Its type, or null for a local file that says none.</param>
/// <param name="IsLocked">Whether it is protected.</param>
/// <param name="Contents">Its contents, as its volume reads them.</param>
public sealed record TiFilesFile(string Name, string? Type, bool IsLocked, byte[] Contents)
{
    /// <summary>
    ///  The extension of such a file, with its dot.
    /// </summary>
    public const string Extension = ".tfi";

    private const int HeaderSize = 128;
    private const int SectorSize = Ti99Directory.SectorSize;
    private const int SectorsAt = 8;
    private const int FlagsAt = 10;
    private const int NameAt = 16;
    private const int ReservedAt = NameAt + Ti99File.NameLength;

    // From the flags to the name, the header is the descriptor record but for the count of sectors, which is before.
    private const int RestAt = 11;

    private static ReadOnlySpan<byte> Mark => "\u0007TIFILES"u8;

    /// <summary>
    ///  Gets whether a file is one of these.
    /// </summary>
    /// <param name="bytes">The file.</param>
    /// <returns>Whether it is.</returns>
    public static bool Is(ReadOnlySpan<byte> bytes) => bytes.Length >= HeaderSize && bytes.StartsWith(Mark);

    /// <summary>
    ///  Reads one.
    /// </summary>
    /// <param name="bytes">The file.</param>
    /// <returns>What is in it.</returns>
    /// <exception cref="InvalidDataException">It is not one, or not all of it is there.</exception>
    public static TiFilesFile Read(ReadOnlySpan<byte> bytes)
    {
        if (!Is(bytes)) { throw new InvalidDataException("The file is not a TIFILES file."); }
        byte[] record = new byte[SectorSize];
        record[Ti99File.FlagsAt] = bytes[FlagsAt];
        record[Ti99File.RecordsPerSectorAt] = bytes[RestAt];
        bytes.Slice(SectorsAt, 2).CopyTo(record.AsSpan(Ti99File.AllocatedAt));
        bytes[(RestAt + 1)..NameAt].CopyTo(record.AsSpan(Ti99File.EndAt));
        Ti99File file = new(0, record);

        // The last sector can be cut to the 128 bytes that a transfer's block has.
        int length = file.Length;
        if (length > bytes.Length - HeaderSize)
        {
            throw new InvalidDataException($"The TIFILES file ends before its {file.Allocated:N0} sectors do.");
        }

        string name = Ti99Directory.Text(bytes.Slice(NameAt, Ti99File.NameLength));
        return new(
            name.Length != 0 && name.All(Ti99Directory.IsNameCharacter) ? name : "",
            file.Type.ToString(),
            file.IsLocked,
            bytes.Slice(HeaderSize, length).ToArray());
    }

    /// <summary>
    ///  Reads a local file as what goes on a disk: one of these with all it says of the file, or any other with no type.
    /// </summary>
    /// <param name="name">The local file's name, without its folder.</param>
    /// <param name="bytes">Its bytes.</param>
    /// <returns>
    ///  The file. Its name is the header's when the local one is what a copy of that has or has another extension, and
    ///  otherwise the local one, without this extension.
    /// </returns>
    /// <exception cref="InvalidDataException">Not all of a TIFILES file is there.</exception>
    public static TiFilesFile FromLocal(string name, byte[] bytes)
    {
        ArgumentNullException.ThrowIfNull(name);
        ArgumentNullException.ThrowIfNull(bytes);
        if (!Is(bytes))
        {
            return new(name, Type: null, IsLocked: false, bytes);
        }

        TiFilesFile file = Read(bytes);
        bool isCopy = name.EndsWith(Extension, StringComparison.OrdinalIgnoreCase);
        return file.Name.Length != 0 && (!isCopy || MediaFileRules.Same(HostFile.SafeName(HostName(file.Name)), name))
            ? file
            : file with { Name = isCopy ? name[..^Extension.Length] : name };
    }

    /// <summary>
    ///  Gets the name of a file's copy. Its slashes, which most names have before what others make an extension, become
    ///  periods.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>The copy's name, before it is made one that every local file system takes.</returns>
    internal static string HostName(string name) => $"{name.Replace('/', '.')}{Extension}";

    /// <summary>
    ///  Writes a file of a disk as one.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The TIFILES file.</returns>
    internal static byte[] Write(Ti99File file, ReadOnlySpan<byte> contents)
    {
        // The count of records of variable length is that of their sectors, which leaves out ones that are not in use.
        int sectors = file.Type.IsProgram || !file.Type.IsVariable
            ? file.Allocated
            : (contents.Length + SectorSize - 1) / SectorSize;

        byte[] bytes = new byte[HeaderSize + (sectors * SectorSize)];
        ReadOnlySpan<byte> record = file.Bytes.Span;
        Mark.CopyTo(bytes);
        BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(SectorsAt), (ushort)sectors);
        bytes[FlagsAt] = record[Ti99File.FlagsAt];
        bytes[RestAt] = record[Ti99File.RecordsPerSectorAt];
        record[Ti99File.EndAt..(Ti99File.CountAt + 2)].CopyTo(bytes.AsSpan(RestAt + 1));
        if (file.Type.IsVariable)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(bytes.AsSpan(NameAt - 2), (ushort)sectors);
        }

        bytes.AsSpan(NameAt, Ti99File.NameLength).Fill((byte)' ');
        Encoding.ASCII.GetBytes(file.Name, bytes.AsSpan(NameAt));
        bytes.AsSpan(ReservedAt, HeaderSize - ReservedAt).Clear();
        contents.CopyTo(bytes.AsSpan(HeaderSize));
        if (file.Type.IsVariable && contents.Length % SectorSize != 0)
        {
            bytes[HeaderSize + contents.Length] = Ti99Records.EndOfSector;
        }

        return bytes;
    }
}
