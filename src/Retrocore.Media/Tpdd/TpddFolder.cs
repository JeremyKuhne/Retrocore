// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Tpdd;

/// <summary>
///  A folder on the host served as a TPDD's disk: each file in it a file on the disk, as DeskLink and the TPDD
///  servers since have served one.
/// </summary>
/// <remarks>
///  <para>
///   The disk is a TPDD's, one bank of 40 files. Its files are the folder's files (not its folders) whose names are 24
///   printable ASCII characters at most and whose size is 65,534 bytes at most, in ordinal order, the first 40 of
///   them; each has attribute <c>'F'</c>. A name from the machine is matched to a file exactly, or else ignoring case,
///   as the host's file system may. The free sectors are the 79 a disk has for files less those the files would take.
///  </para>
///  <para>
///   Writes go to the folder as they arrive, so a file the machine saves is there to open at once; there is nothing
///   to save, and a session's writes are not undone by restoring the machine's state. A name the host cannot take
///   (one with <c>\ / : * ? " &lt; &gt; |</c>, or ending in a dot or a space) is refused with a parameter error.
///  </para>
/// </remarks>
public sealed class TpddFolder : TpddVolume
{
    private const int SectorsForFiles = 79;

    private FileStream? _writing;

    /// <summary>
    ///  Serves a folder.
    /// </summary>
    /// <param name="path">The folder.</param>
    /// <param name="writeProtected">Whether to refuse writes.</param>
    public TpddFolder(string path, bool writeProtected = false)
    {
        ArgumentException.ThrowIfNullOrEmpty(path);
        Path = System.IO.Path.GetFullPath(path);
        IsWriteProtected = writeProtected;
    }

    /// <summary>
    ///  Gets the folder.
    /// </summary>
    public string Path { get; }

    /// <inheritdoc/>
    public override TpddModel Model => TpddModel.Tpdd1;

    /// <inheritdoc/>
    public override bool IsWriteProtected { get; }

    /// <inheritdoc/>
    public override IReadOnlyList<TpddEntry> List(int bank)
    {
        List<TpddEntry> entries = [];
        if (!Directory.Exists(Path)) { return entries; }
        foreach (FileInfo file in new DirectoryInfo(Path).EnumerateFiles()
            .Where(file => IsServed(file))
            .OrderBy(file => file.Name, StringComparer.Ordinal)
            .Take(DirectorySize))
        {
            entries.Add(new(TpddNames.FromText(file.Name), (byte)'F', (int)file.Length));
        }

        return entries;
    }

    /// <inheritdoc/>
    public override int FreeSectors(int bank)
    {
        int used = List(bank).Sum(entry => (entry.Size + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize);
        return Math.Max(0, SectorsForFiles - used);
    }

    /// <inheritdoc/>
    public override byte Read(int bank, ReadOnlySpan<byte> name, out byte[] data)
    {
        data = [];
        if (Locate(name) is not FileInfo file) { return TpddError.FileNotFound; }
        try
        {
            data = File.ReadAllBytes(file.FullName);
            return TpddError.None;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            return TpddError.ReadTimeout;
        }
    }

    /// <inheritdoc/>
    public override byte Create(int bank, ReadOnlySpan<byte> name, byte attribute)
    {
        EndWrite();
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        if (HostName(name) is not string host) { return TpddError.Parameter; }
        if (Locate(name) is not null) { return TpddError.OpenFormatMismatch; }
        if (List(0).Count >= DirectorySize) { return TpddError.DirectoryFull; }
        return OpenWrite(System.IO.Path.Join(Path, host), FileMode.CreateNew);
    }

    /// <inheritdoc/>
    public override byte BeginAppend(int bank, ReadOnlySpan<byte> name)
    {
        EndWrite();
        if (Locate(name) is not FileInfo file) { return TpddError.FileNotFound; }
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        return OpenWrite(file.FullName, FileMode.Append);
    }

    /// <inheritdoc/>
    public override byte Append(ReadOnlySpan<byte> data)
    {
        if (_writing is not { } stream) { return TpddError.OpenFormatMismatch; }
        if (stream.Length + data.Length > TpddEntry.MaxSize) { return TpddError.FileTooLong; }
        try
        {
            stream.Write(data);
            stream.Flush();
            return TpddError.None;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            return TpddError.DiskFull;
        }
    }

    /// <inheritdoc/>
    public override void EndWrite()
    {
        try
        {
            _writing?.Dispose();
        }
        catch (IOException)
        {
            // What was written was flushed as it came; a failure to close leaves it there.
        }

        _writing = null;
    }

    /// <inheritdoc/>
    public override byte Delete(int bank, ReadOnlySpan<byte> name)
    {
        EndWrite();
        if (Locate(name) is not FileInfo file) { return TpddError.FileNotFound; }
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        try
        {
            file.Delete();
            return TpddError.None;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            return TpddError.WriteProtected;
        }
    }

    /// <inheritdoc/>
    public override byte Rename(int bank, ReadOnlySpan<byte> name, ReadOnlySpan<byte> newName, byte attribute)
    {
        EndWrite();
        if (Locate(name) is not FileInfo file) { return TpddError.FileNotFound; }
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        if (HostName(newName) is not string host) { return TpddError.Parameter; }
        if (Locate(newName) is FileInfo other && other.FullName != file.FullName) { return TpddError.FileExists; }
        try
        {
            file.MoveTo(System.IO.Path.Join(Path, host));
            return TpddError.None;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            return TpddError.WriteProtected;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A folder is never formatted: formatting would delete the host's files, so it is refused as a write-protected
    ///   disk is.
    ///  </para>
    /// </remarks>
    public override byte Format() => TpddError.WriteProtected;

    private static bool IsServed(FileInfo file) => file.Length <= TpddEntry.MaxSize
        && file.Name.Length <= TpddEntry.NameSize
        && file.Name.All(c => c is >= ' ' and <= '~')
        && (file.Attributes & (FileAttributes.Hidden | FileAttributes.System)) == 0;

    // The host's name for a name from the machine, or null for one the host cannot take.
    private static string? HostName(ReadOnlySpan<byte> name)
    {
        ReadOnlySpan<byte> trimmed = TpddNames.Trim(name);
        if (trimmed.IsEmpty) { return null; }
        foreach (byte b in trimmed)
        {
            if (b is < (byte)' ' or > (byte)'~' || "\\/:*?\"<>|".Contains((char)b)) { return null; }
        }

        string text = Encoding.ASCII.GetString(trimmed);
        return text is "." or ".." || text.EndsWith('.') || text.EndsWith(' ') ? null : text;
    }

    private FileInfo? Locate(ReadOnlySpan<byte> name)
    {
        if (HostName(name) is not string host || !Directory.Exists(Path)) { return null; }
        FileInfo? folded = null;
        foreach (FileInfo file in new DirectoryInfo(Path).EnumerateFiles().Where(file => IsServed(file)))
        {
            if (file.Name == host) { return file; }
            if (folded is null && string.Equals(file.Name, host, StringComparison.OrdinalIgnoreCase)) { folded = file; }
        }

        return folded;
    }

    private byte OpenWrite(string path, FileMode mode)
    {
        try
        {
            _writing = new FileStream(path, mode, FileAccess.Write, FileShare.Read);
            return TpddError.None;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            return TpddError.WriteProtected;
        }
    }
}
