// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Buffers.Binary;
using System.Diagnostics.CodeAnalysis;
using System.Formats.Tar;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's files in one archive, read a file at a time (<c>docs/Desktop.md</c>).
/// </summary>
/// <remarks>
///  <para>
///   It is an ordinary <c>.tar.zst</c>, so <c>tar</c> and the archive programs open it. Each file of the tar is a
///   Zstandard frame of its own, and a frame that decompressors skip, at the end, says where each one is, so reading a
///   file decompresses nothing else. Zstandard is the fastest to decompress of the formats .NET has built in.
///  </para>
/// </remarks>
internal sealed class SdkArchive
{
    /// <summary>
    ///  The archive's name, beside the program.
    /// </summary>
    internal const string FileName = "Sdk.tar.zst";

    // The folder of the tar that holds the files, so extracting it beside the program makes the SDK's folder.
    private const string TopFolder = "Sdk/";

    // The level past which the files get no smaller. The level hardly changes how fast they decompress.
    private const int Level = 19;

    // Zstandard's frame for others' data: its magic, then its length.
    private const uint SkippableMagic = 0x184D_2A50;
    private const int SkippableHeaderSize = 8;

    // The end of the file: the index's compressed and whole lengths, the digest and the mark.
    private const int FooterSize = sizeof(int) + sizeof(int) + SHA256.HashSizeInBytes + 8;

    // A tar's file follows its header block.
    private const int TarBlock = 512;

    private static ReadOnlySpan<byte> Mark => "RCSDKIX1"u8;

    // A file's names, as the system tells paths apart.
    private static readonly StringComparer s_names = OperatingSystem.IsWindows() || OperatingSystem.IsMacOS()
        ? StringComparer.OrdinalIgnoreCase
        : StringComparer.Ordinal;

    private readonly SafeFileHandle _file;
    private readonly Dictionary<string, SdkArchiveEntry> _entries;
    private readonly HashSet<string> _folders;

    private SdkArchive(SafeFileHandle file, Dictionary<string, SdkArchiveEntry> entries, string digest)
    {
        _file = file;
        _entries = entries;
        Digest = digest;
        _folders = [with(s_names)];
        foreach (string name in entries.Keys)
        {
            int end = name.LastIndexOf('/');
            while (end > 0 && _folders.Add(name[..end])) { end = name.LastIndexOf('/', end - 1); }
        }
    }

    /// <summary>
    ///  Gets the digest of the archive's files, in hexadecimal, which another version's differs from.
    /// </summary>
    internal string Digest { get; }

    /// <summary>
    ///  Gets the files' names, relative to the SDK's folder, with forward slashes.
    /// </summary>
    internal IReadOnlyCollection<string> Names => _entries.Keys;

    /// <summary>
    ///  Closes the archive, which nothing reads any more.
    /// </summary>
    internal void Close() => _file.Dispose();

    /// <summary>
    ///  Opens an archive, which stays open for reading until it is closed.
    /// </summary>
    /// <param name="path">The archive.</param>
    /// <returns>The archive.</returns>
    /// <exception cref="InvalidDataException">
    ///  It is not an archive that <see cref="Write"/> made, or not all of one.
    /// </exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    internal static SdkArchive Open(string path)
    {
        SafeFileHandle file = File.OpenHandle(path, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete);
        try
        {
            long length = RandomAccess.GetLength(file);
            Span<byte> footer = stackalloc byte[FooterSize];
            if (length < FooterSize) { throw Damaged(path); }
            ReadExactly(file, footer, length - FooterSize);
            int compressed = BinaryPrimitives.ReadInt32LittleEndian(footer);
            int whole = BinaryPrimitives.ReadInt32LittleEndian(footer[sizeof(int)..]);
            bool isWhole = footer.EndsWith(Mark) && compressed >= 0 && whole >= 0 && compressed <= length - FooterSize;
            if (!isWhole) { throw Damaged(path); }
            byte[] packed = new byte[compressed];
            ReadExactly(file, packed, length - FooterSize - compressed);
            byte[] index = new byte[whole];
            Decompress(packed, index, path);

            string digest = Convert.ToHexStringLower(footer.Slice(2 * sizeof(int), SHA256.HashSizeInBytes));
            return new(file, ReadIndex(index), digest);
        }
        catch
        {
            file.Dispose();
            throw;
        }
    }

    /// <summary>
    ///  Gets whether the archive has a file.
    /// </summary>
    /// <param name="name">The file's name, as <see cref="Names"/> has it.</param>
    /// <returns>Whether it is there.</returns>
    internal bool Contains(string name) => _entries.ContainsKey(name);

    /// <summary>
    ///  Gets whether the archive has files in a folder.
    /// </summary>
    /// <param name="name">The folder's name, without a slash at its end.</param>
    /// <returns>Whether it is there.</returns>
    internal bool ContainsFolder(string name) => name.Length == 0 || _folders.Contains(name);

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <typeparam name="T">What is made of it.</typeparam>
    /// <param name="name">The file's name, as <see cref="Names"/> has it.</param>
    /// <param name="make">Makes the result from the file's bytes, which are gone once it returns.</param>
    /// <param name="result">The result.</param>
    /// <returns>Whether the file is there.</returns>
    /// <exception cref="InvalidDataException">The archive is damaged.</exception>
    /// <exception cref="IOException">The archive cannot be read.</exception>
    internal bool TryRead<T>(string name, Func<ReadOnlySpan<byte>, T> make, [MaybeNullWhen(returnValue: false)] out T result)
    {
        if (!_entries.TryGetValue(name, out SdkArchiveEntry entry))
        {
            result = default;
            return false;
        }

        byte[] packed = ArrayPool<byte>.Shared.Rent(entry.Compressed);
        byte[] frame = ArrayPool<byte>.Shared.Rent(entry.Whole);
        try
        {
            Span<byte> read = packed.AsSpan(0, entry.Compressed);
            ReadExactly(_file, read, entry.Offset);
            Span<byte> whole = frame.AsSpan(0, entry.Whole);
            Decompress(read, whole, name);
            result = make(whole.Slice(TarBlock, entry.Length));
            return true;
        }
        finally
        {
            ArrayPool<byte>.Shared.Return(packed);
            ArrayPool<byte>.Shared.Return(frame);
        }
    }

    /// <summary>
    ///  Writes an archive. The same files give the same archive, whenever it is written.
    /// </summary>
    /// <param name="path">The archive, which is replaced.</param>
    /// <param name="files">The files, each with its name relative to the SDK's folder, with forward slashes.</param>
    /// <exception cref="IOException">A file cannot be read, or the archive cannot be written.</exception>
    internal static void Write(string path, IEnumerable<(string Name, string Path)> files)
    {
        (string Name, string Path)[] sorted = [.. files.OrderBy(file => file.Name, StringComparer.Ordinal)];
        (byte[] Packed, int Whole, int Length)[] frames = new (byte[], int, int)[sorted.Length];
        Parallel.For(0, sorted.Length, index =>
        {
            byte[] contents = File.ReadAllBytes(sorted[index].Path);
            byte[] whole = TarFrame(sorted[index].Name, contents);
            frames[index] = (Compress(whole), whole.Length, contents.Length);
        });

        using FileStream output = new(path, FileMode.Create, FileAccess.Write);
        using IncrementalHash digest = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        using MemoryStream index = new();
        using (BinaryWriter writer = new(index, Encoding.UTF8, leaveOpen: true))
        {
            writer.Write(sorted.Length);
            for (int number = 0; number < sorted.Length; number++)
            {
                (byte[] packed, int whole, int length) = frames[number];
                writer.Write(sorted[number].Name);
                writer.Write(output.Position);
                writer.Write(packed.Length);
                writer.Write(whole);
                writer.Write(length);
                output.Write(packed);
                digest.AppendData(packed);
            }
        }

        // Two empty blocks end a tar.
        output.Write(Compress(new byte[2 * TarBlock]));

        byte[] compressed = Compress(index.ToArray());
        Span<byte> header = stackalloc byte[SkippableHeaderSize];
        BinaryPrimitives.WriteUInt32LittleEndian(header, SkippableMagic);
        BinaryPrimitives.WriteInt32LittleEndian(header[sizeof(uint)..], compressed.Length + FooterSize);
        output.Write(header);
        output.Write(compressed);

        Span<byte> footer = stackalloc byte[FooterSize];
        BinaryPrimitives.WriteInt32LittleEndian(footer, compressed.Length);
        BinaryPrimitives.WriteInt32LittleEndian(footer[sizeof(int)..], checked((int)index.Length));

        // The names are the files' too: the digest is of each frame, whose tar header has its name.
        digest.GetHashAndReset(footer[(2 * sizeof(int))..]);
        Mark.CopyTo(footer[^Mark.Length..]);
        output.Write(footer);
    }

    private static byte[] TarFrame(string name, byte[] contents)
    {
        using MemoryStream stream = new();
        using (TarWriter writer = new(stream, TarEntryFormat.Ustar, leaveOpen: true))
        {
            // Without extended headers, which would come before the file, a name has one header block.
            writer.WriteEntry(new UstarTarEntry(TarEntryType.RegularFile, TopFolder + name)
            {
                DataStream = new MemoryStream(contents),
                ModificationTime = DateTimeOffset.UnixEpoch
            });
        }

        // The writer ends the tar after each file, where only the last has an end: what is left is the header block and
        // the file, padded to whole blocks.
        int size = TarBlock + ((contents.Length + TarBlock - 1) / TarBlock * TarBlock);
        return stream.GetBuffer().AsSpan(0, size).ToArray();
    }

    private static byte[] Compress(byte[] data)
    {
        using ZstandardEncoder encoder = new(Level);
        byte[] packed = new byte[checked((int)ZstandardEncoder.GetMaxCompressedLength(data.Length))];
        return encoder.Compress(data, packed, out _, out int written, isFinalBlock: true) == OperationStatus.Done
            ? packed[..written]
            : throw new InvalidOperationException("The file does not compress.");
    }

    private static void Decompress(ReadOnlySpan<byte> packed, Span<byte> whole, string name)
    {
        bool isWhole = ZstandardDecoder.TryDecompress(packed, whole, out int written) && written == whole.Length;
        if (!isWhole) { throw Damaged(name); }
    }

    private static Dictionary<string, SdkArchiveEntry> ReadIndex(byte[] index)
    {
        using BinaryReader reader = new(new MemoryStream(index), Encoding.UTF8);
        int count = reader.ReadInt32();
        Dictionary<string, SdkArchiveEntry> entries = new(count, s_names);
        for (int number = 0; number < count; number++)
        {
            entries.Add(reader.ReadString(), new(reader.ReadInt64(), reader.ReadInt32(), reader.ReadInt32(), reader.ReadInt32()));
        }

        return entries;
    }

    private static void ReadExactly(SafeFileHandle file, Span<byte> buffer, long offset)
    {
        while (!buffer.IsEmpty)
        {
            int read = RandomAccess.Read(file, buffer, offset);
            if (read == 0) { throw new EndOfStreamException("The SDK's archive ends early."); }
            buffer = buffer[read..];
            offset += read;
        }
    }

    private static InvalidDataException Damaged(string name) => new($"The SDK's archive is damaged: {name}.");
}
