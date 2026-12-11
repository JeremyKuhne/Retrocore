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
///   The disk is a TPDD's, one bank of 40 files. Its files are the folder's files (not its folders, links, or hidden
///   or system files) whose names the host and the drive can both carry and whose size is 65,534 bytes at most, in
///   ordinal order, the first 40 of them; each has attribute <c>'F'</c>. The Model 100's DOSes write 6.2 names padded
///   before the dot (<c>TEST  .DO</c>), as DeskLink serves them, so a host file with such a name (<c>TEST.DO</c>) is
///   listed padded, and a name from the machine loses the spaces before its dot. It is matched to a file exactly, or
///   else ignoring case. The free sectors are the 79 a disk has for files less those the files would
///   take; the folder does not hold the machine to them, only each file to 65,534 bytes.
///  </para>
///  <para>
///   Writes go to the folder as they arrive, so a file the machine saves is there to open at once; there is nothing to
///   save, and a session's writes are not undone by restoring the machine's state. A name is one the host can carry if
///   it is printable ASCII without <c>\ / : * ? " &lt; &gt; |</c>, does not end in a dot or a space, and is not a
///   device's name on Windows (<c>CON</c>, <c>CONIN$</c>, <c>CONOUT$</c>, <c>PRN</c>, <c>AUX</c>, <c>NUL</c>,
///   <c>COM0</c>-<c>COM9</c>, <c>LPT0</c>-<c>LPT9</c>, with or without an extension); creating or renaming to another
///   is refused with a parameter error. A folder that cannot be read serves no files.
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
    public override bool IsWriteProtected { get; set; }

    /// <inheritdoc/>
    public override IReadOnlyList<TpddEntry> List(int bank)
    {
        CheckBank(bank);
        return [.. Served().Select(file => new TpddEntry(ClientName(file.Name), (byte)'F', (int)file.Length))];
    }

    /// <inheritdoc/>
    public override int FreeSectors(int bank)
    {
        CheckBank(bank);
        int used = List(bank).Sum(entry => (entry.Size + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize);
        return Math.Max(0, SectorsForFiles - used);
    }

    /// <inheritdoc/>
    public override byte Read(int bank, ReadOnlySpan<byte> name, out byte[] data)
    {
        CheckBank(bank);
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
        CheckBank(bank);
        EndWrite();
        if (HostName(name) is not string host) { return TpddError.Parameter; }
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        if (Locate(name) is not null) { return TpddError.FileExists; }
        if (List(0).Count >= DirectorySize) { return TpddError.DirectoryFull; }
        return OpenWrite(System.IO.Path.Join(Path, host), FileMode.CreateNew);
    }

    /// <inheritdoc/>
    public override byte BeginAppend(int bank, ReadOnlySpan<byte> name)
    {
        CheckBank(bank);
        EndWrite();
        if (Locate(name) is not FileInfo file) { return TpddError.FileNotFound; }
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        return OpenWrite(file.FullName, FileMode.Append);
    }

    /// <inheritdoc/>
    public override byte Append(ReadOnlySpan<byte> data)
    {
        if (_writing is not { } stream) { return TpddError.OpenFormatMismatch; }
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        try
        {
            if (stream.Length + data.Length > TpddEntry.MaxSize) { return TpddError.FileTooLong; }
            stream.Write(data);
            stream.Flush();
            return TpddError.None;
        }
        catch (UnauthorizedAccessException)
        {
            return TpddError.WriteProtected;
        }
        catch (IOException)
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
        CheckBank(bank);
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
            // The host would not let it go, as a file another program has open.
            return TpddError.WriteProtected;
        }
    }

    /// <inheritdoc/>
    public override byte Rename(int bank, ReadOnlySpan<byte> name, ReadOnlySpan<byte> newName, byte attribute)
    {
        CheckBank(bank);
        EndWrite();
        if (HostName(newName) is not string host) { return TpddError.Parameter; }
        if (Locate(name) is not FileInfo file) { return TpddError.FileNotFound; }
        if (IsWriteProtected) { return TpddError.WriteProtected; }
        if (Locate(newName) is FileInfo other && other.FullName != file.FullName) { return TpddError.FileExists; }
        try
        {
            file.MoveTo(System.IO.Path.Join(Path, host));
            return TpddError.None;
        }
        catch (UnauthorizedAccessException)
        {
            return TpddError.WriteProtected;
        }
        catch (IOException) when (File.Exists(System.IO.Path.Join(Path, host)))
        {
            // A file the folder does not serve, such as a hidden one, already has the name.
            return TpddError.FileExists;
        }
        catch (IOException)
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
        && (file.Attributes & (FileAttributes.Hidden | FileAttributes.System | FileAttributes.ReparsePoint)) == 0
        && file.Name.Length <= TpddEntry.NameSize
        && HostName(Encoding.ASCII.GetBytes(file.Name)) == file.Name;

    // The host's name for a name from the machine, or null for one the host cannot take.
    private static string? HostName(ReadOnlySpan<byte> name)
    {
        ReadOnlySpan<byte> trimmed = TpddNames.Trim(name);
        if (trimmed.IsEmpty || trimmed.Length > TpddEntry.NameSize) { return null; }
        foreach (byte b in trimmed)
        {
            if (b is < (byte)' ' or > (byte)'~' || "\\/:*?\"<>|".Contains((char)b)) { return null; }
        }

        // The Model 100's 6.2 names come padded before the dot ("TEST  .DO"); the host's file has none.
        string text = Encoding.ASCII.GetString(trimmed);
        int dot = text.LastIndexOf('.');
        if (dot > 0) { text = string.Concat(text.AsSpan(0, dot).TrimEnd(' '), text.AsSpan(dot)); }
        if (text is "." or ".." || text.StartsWith('.') || text.EndsWith('.') || text.EndsWith(' ')) { return null; }
        string stem = text.Split('.')[0].TrimEnd(' ').ToUpperInvariant();
        if (stem is "CON" or "PRN" or "AUX" or "NUL" or "CONIN$" or "CONOUT$") { return null; }
        bool port = stem.Length == 4 && stem[..3] is "COM" or "LPT" && char.IsAsciiDigit(stem[3]);
        return port ? null : text;
    }

    // The name the machine sees for a host file: a 6.2 name padded to six before its dot, as the Model 100's DOSes
    // write and look for them; any other as it is.
    private static byte[] ClientName(string name)
    {
        int dot = name.LastIndexOf('.');
        bool sixTwo = dot is > 0 and <= 6 && name.Length - dot - 1 is 1 or 2 && name.IndexOf('.') == dot;
        return TpddNames.FromText(sixTwo ? string.Concat(name.AsSpan(0, dot).ToString().PadRight(6), name.AsSpan(dot)) : name);
    }

    // The files served, in order: the first 40 the drive can carry.
    private List<FileInfo> Served()
    {
        try
        {
            if (!Directory.Exists(Path)) { return []; }
            return [.. new DirectoryInfo(Path).EnumerateFiles()
                .Where(IsServed)
                .OrderBy(file => file.Name, StringComparer.Ordinal)
                .Take(DirectorySize)];
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Security.SecurityException)
        {
            return [];
        }
    }

    private FileInfo? Locate(ReadOnlySpan<byte> name)
    {
        if (HostName(name) is not string host) { return null; }
        List<FileInfo> files = Served();
        return files.FirstOrDefault(file => file.Name == host)
            ?? files.FirstOrDefault(file => string.Equals(file.Name, host, StringComparison.OrdinalIgnoreCase));
    }

    private byte OpenWrite(string path, FileMode mode)
    {
        try
        {
            _writing = new FileStream(path, mode, FileAccess.Write, FileShare.Read);
            return TpddError.None;
        }
        catch (UnauthorizedAccessException)
        {
            return TpddError.WriteProtected;
        }
        catch (IOException) when (mode == FileMode.CreateNew && File.Exists(path))
        {
            // A file the folder does not serve, such as a hidden one or one too long, already has the name.
            return TpddError.FileExists;
        }
        catch (IOException)
        {
            return TpddError.DiskFull;
        }
    }
}
