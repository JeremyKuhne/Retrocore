// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Hosting;

/// <summary>
///  Keeps the ROMs built from the SDK's sources in a folder, for the program's later runs.
/// </summary>
/// <remarks>
///  <para>
///   An image is used only by the program that kept it, with the same SDK archive: each has a folder of its own, and
///   the first image a program keeps removes the others' folders. An image of sources in a folder has their
///   fingerprints too, so one is built again when a source is edited. What cannot be read or written is only not kept,
///   as with a program in a folder the user may not write.
///  </para>
/// </remarks>
/// <param name="folder">The folder.</param>
/// <param name="program">What names the program and its archive (<see cref="Stamp"/>).</param>
internal sealed class SdkRomCache(string folder, string program)
{
    /// <summary>
    ///  The folder's name, beside the program or in local data.
    /// </summary>
    internal const string FolderName = "RomCache";

    // The bytes of a name's digest, which are enough to tell a program's images apart.
    private const int NameSize = 16;

    private readonly string _folder = Path.Join(folder, Name(program));
    private readonly Lock _lock = new();
    private bool? _writes;

    /// <summary>
    ///  Gets or sets the cache for the machines this process builds without a debugger, or null for none.
    /// </summary>
    internal static SdkRomCache? Current { get; set; }

    /// <summary>
    ///  Gets the cache in the folder the program runs from.
    /// </summary>
    /// <returns>The cache.</returns>
    internal static SdkRomCache BesideProgram() => In(AppContext.BaseDirectory);

    /// <summary>
    ///  Gets the cache in another folder, for a program whose own can't be written, or must stay as it is.
    /// </summary>
    /// <param name="parent">The folder that has the cache's.</param>
    /// <returns>The cache.</returns>
    internal static SdkRomCache In(string parent) => new(Path.Join(parent, FolderName), Stamp(AppContext.BaseDirectory));

    /// <summary>
    ///  Describes the program in a folder and its SDK archive, by their files' names, lengths and times, which differ
    ///  after an update or a build.
    /// </summary>
    /// <param name="folder">The program's folder.</param>
    /// <returns>The description.</returns>
    internal static string Stamp(string folder)
    {
        EnumerationOptions options = new() { MatchCasing = MatchCasing.CaseInsensitive };
        DirectoryInfo directory = new(folder);
        IEnumerable<FileInfo> files = [.. directory.EnumerateFiles("Retrocore*", options), .. directory.EnumerateFiles(SdkArchive.FileName, options)];
        return string.Concat(files
            .Where(file => file.Extension.ToLowerInvariant() is "" or ".exe" or ".dll" or ".zst")
            .OrderBy(file => file.Name, StringComparer.Ordinal)
            .Select(file => FormattableString.Invariant($"{file.Name}|{file.Length}|{file.LastWriteTimeUtc.Ticks}\n")));
    }

    /// <summary>
    ///  Gets a kept ROM while the sources it was built from are the same.
    /// </summary>
    /// <param name="key">The ROM source and options.</param>
    /// <param name="symbols">Whether the image needs BASIC symbols.</param>
    /// <param name="source">The root read by the machine's builder.</param>
    /// <returns>The image, or null when it needs assembling.</returns>
    internal SdkRomImage? Find(SdkRomImageKey key, bool symbols, AssemblySource source)
    {
        string identity = Identity(key, symbols);
        try
        {
            byte[] bytes = File.ReadAllBytes(PathOf(identity));
            ReadOnlySpan<byte> body = bytes.AsSpan(SHA256.HashSizeInBytes..);
            if (!bytes.AsSpan(0, SHA256.HashSizeInBytes).SequenceEqual(SHA256.HashData(body))) { return null; }
            using BinaryReader reader = new(new MemoryStream(bytes, SHA256.HashSizeInBytes, body.Length), Encoding.UTF8);
            return reader.ReadString() == identity && Read(reader) is { } image && image.Matches(source) ? image : null;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Keeps a ROM.
    /// </summary>
    /// <param name="key">The ROM source and options.</param>
    /// <param name="symbols">Whether the image needs BASIC symbols.</param>
    /// <param name="image">The image and its dependency fingerprints.</param>
    internal void Save(SdkRomImageKey key, bool symbols, SdkRomImage image)
    {
        // None of the machines' ROMs is out of its load order; a source of the user's could be.
        if (image.Result.Sections.Any(section => section.HasNonlinearLoad) || !Writes()) { return; }

        string identity = Identity(key, symbols);
        using MemoryStream stream = new();
        stream.SetLength(SHA256.HashSizeInBytes);
        stream.Position = SHA256.HashSizeInBytes;
        using (BinaryWriter writer = new(stream, Encoding.UTF8, leaveOpen: true))
        {
            writer.Write(identity);
            Write(writer, image);
        }

        Span<byte> bytes = stream.GetBuffer().AsSpan(0, checked((int)stream.Length));
        SHA256.HashData(bytes[SHA256.HashSizeInBytes..], bytes);

        // Another window of the program can be keeping the same ROM, so it goes in whole, under its name at the end.
        string path = PathOf(identity);
        string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
        try
        {
            File.WriteAllBytes(temporary, bytes);
            File.Move(temporary, path, overwrite: true);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            TryDelete(() => File.Delete(temporary));
        }
    }

    // Makes the program's folder before its first image, and removes those of the programs that were here before.
    private bool Writes()
    {
        lock (_lock)
        {
            if (_writes is { } known) { return known; }
            try
            {
                Directory.CreateDirectory(_folder);
                foreach (string other in Directory.EnumerateDirectories(folder))
                {
                    string name = Path.GetFileName(other);
                    bool isOurs = name.Length == 2 * NameSize && name.All(char.IsAsciiHexDigitLower);
                    if (isOurs && other != _folder) { TryDelete(() => Directory.Delete(other, recursive: true)); }
                }

                _writes = true;
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                _writes = false;
            }

            return _writes.Value;
        }
    }

    private static void TryDelete(Action delete)
    {
        try
        {
            delete();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // It is only in the way: the next program to keep a first image tries again.
        }
    }

    private string PathOf(string identity) => Path.Join(_folder, $"{Name(identity)}.rom");

    private static string Name(string text) =>
        Convert.ToHexStringLower(SHA256.HashData(MemoryMarshal.AsBytes(text.AsSpan())).AsSpan(0, NameSize));

    // Everything the image comes from but its sources' text. A file of an archive goes by its name there and the
    // archive's digest, so the program's folder can move.
    private static string Identity(SdkRomImageKey key, bool symbols) => FormattableString.Invariant(
        $"{Place(key.Path)}|{key.Cpu}|{key.Origin}|{key.Size}|{key.Width}|{key.Trim}|{key.AllowsBanked}|{(key.Fallback is { } fallback ? Place(fallback) : "")}|{key.Symbols}|{key.Limits}|{symbols}");

    private static string Place(string path) =>
        SdkFiles.Find(path) is { } found ? $"{found.Archive.Digest}/{found.Name}" : Path.GetFullPath(path);

    private static void Write(BinaryWriter writer, SdkRomImage image)
    {
        writer.Write(image.Root);
        writer.Write(image.Includes.Count);
        foreach ((string path, byte[] hash) in image.Includes)
        {
            writer.Write(path);
            writer.Write(hash);
        }

        writer.Write(image.Result.Sections.Count);
        foreach (AssemblySection section in image.Result.Sections)
        {
            writer.Write(section.Name);
            writer.Write(section.Origin);
            writer.Write(section.RunOrigin);
            writer.Write(section.Size);
            writer.Write(section.Bytes.Length);
            writer.Write(section.Bytes.Span);
        }

        IReadOnlyDictionary<string, long> names = image.Result.Symbols;
        IReadOnlyDictionary<string, long> historical = image.Result.SymbolsWithHistoricalNames;
        Write(writer, names);
        writer.Write(!ReferenceEquals(names, historical));
        if (!ReferenceEquals(names, historical)) { Write(writer, historical); }
    }

    private static void Write(BinaryWriter writer, IReadOnlyDictionary<string, long> symbols)
    {
        writer.Write(symbols.Count);
        foreach ((string name, long value) in symbols)
        {
            writer.Write(name);
            writer.Write(value);
        }
    }

    private static SdkRomImage Read(BinaryReader reader)
    {
        byte[] root = reader.ReadBytes(SHA256.HashSizeInBytes);
        (string, byte[])[] includes = new (string, byte[])[reader.ReadInt32()];
        for (int index = 0; index < includes.Length; index++)
        {
            includes[index] = (reader.ReadString(), reader.ReadBytes(SHA256.HashSizeInBytes));
        }

        AssemblySection[] sections = new AssemblySection[reader.ReadInt32()];
        for (int index = 0; index < sections.Length; index++)
        {
            string name = reader.ReadString();
            int origin = reader.ReadInt32();
            int runOrigin = reader.ReadInt32();
            int size = reader.ReadInt32();
            sections[index] = new(name, origin, runOrigin, size, reader.ReadBytes(reader.ReadInt32()));
        }

        Dictionary<string, long> names = ReadSymbols(reader);
        return new(new AssemblyResult(sections, names, reader.ReadBoolean() ? ReadSymbols(reader) : names), root, includes);
    }

    private static Dictionary<string, long> ReadSymbols(BinaryReader reader)
    {
        int count = reader.ReadInt32();
        Dictionary<string, long> symbols = new(count, StringComparer.Ordinal);
        for (int index = 0; index < count; index++) { symbols.Add(reader.ReadString(), reader.ReadInt64()); }
        return symbols;
    }
}
