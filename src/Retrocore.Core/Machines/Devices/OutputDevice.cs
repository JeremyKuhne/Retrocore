// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A printer or serial port's output: what the machine sends goes to a file the host names, and is held, none lost,
///  while there is none.
/// </summary>
/// <remarks>
///  <para>
///   The machine calls <see cref="Send"/>, on the thread that runs it. With a file, bytes wait until
///   <see cref="FlushThreshold"/> of them have come or the host calls <see cref="Flush"/>, so what is held stays
///   small; with none, they are held until one is named, as <see cref="Attach(Stream, string, string)"/> writes them first. A machine's reset
///   leaves them, as it leaves what a real printer printed.
///  </para>
///  <para>
///   A file that cannot be written keeps its place, with the failure as its media's
///   <see cref="MediaState.Warning"/>, and from the write that failed on the bytes are held again until another file
///   takes them; the file may already have some of them. Nothing here is thread-safe: the host calls it only while
///   the machine is not running a step.
///  </para>
/// </remarks>
public sealed class OutputDevice : IOutputDevice
{
    /// <summary>
    ///  How many bytes wait for a file before <see cref="Send"/> writes them.
    /// </summary>
    public const int FlushThreshold = 4096;

    /// <summary>
    ///  How many bytes wait for the host while it watches, before later ones are left out of what it is shown.
    /// </summary>
    public const int WatchLimit = 64 * 1024;

    // The format of a text file.
    private const string TextFormat = "TXT";

    private List<byte> _held = [];
    private Stream? _file;
    private string? _label;
    private string _format = "";
    private string? _warning;
    private string? _notice;
    private List<byte>? _watched;

    /// <summary>
    ///  Creates the device with no file.
    /// </summary>
    /// <param name="id">Its identifier, such as <c>printer</c>.</param>
    /// <param name="kind">A <see cref="DeviceKind.Printer"/> or a <see cref="DeviceKind.SerialPort"/>.</param>
    /// <param name="info">What it is.</param>
    public OutputDevice(string id, DeviceKind kind, DeviceInfo info)
    {
        ArgumentException.ThrowIfNullOrEmpty(id);
        ArgumentNullException.ThrowIfNull(info);
        if (kind is not (DeviceKind.Printer or DeviceKind.SerialPort))
        {
            throw new ArgumentOutOfRangeException(nameof(kind), kind, "An output device is a printer or a serial port.");
        }

        Id = id;
        Kind = kind;
        Info = info;
    }

    /// <summary>
    ///  Creates a printer with no file.
    /// </summary>
    /// <param name="description">What it is, such as <c>Centronics parallel printer</c>.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">Its identifier.</param>
    /// <param name="name">Its name.</param>
    /// <returns>The printer.</returns>
    public static OutputDevice Printer(
        string description,
        string controller,
        string id = "printer",
        string name = "Printer") => new(
        id,
        DeviceKind.Printer,
        new DeviceInfo
        {
            Name = name,
            Description = description,
            Controller = controller,
            SaveFormats = ["txt", "prn"],
            Operations = MediaOperations.Record | MediaOperations.Eject
        });

    /// <summary>
    ///  Creates a serial port's output with no file.
    /// </summary>
    /// <param name="id">Its identifier, such as <c>serial</c>.</param>
    /// <param name="name">Its name, such as <c>Serial port A</c>.</param>
    /// <param name="description">What it is, such as <c>RS-232 serial port</c>.</param>
    /// <param name="controller">What drives it, such as <c>the SIO's channel A</c>.</param>
    /// <returns>The serial port.</returns>
    public static OutputDevice SerialPort(string id, string name, string description, string controller) => new(
        id,
        DeviceKind.SerialPort,
        new DeviceInfo
        {
            Name = name,
            Description = description,
            Controller = controller,
            SaveFormats = ["txt", "bin"],
            Operations = MediaOperations.Record | MediaOperations.Eject
        });

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind { get; }

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <inheritdoc/>
    public MediaState? Media => _label is null
        ? null
        : new MediaState(_label, _format, WriteProtected: false, Changed: false) { Warning = _warning };

    /// <inheritdoc/>
    public DeviceActivity Activity => DeviceActivity.Idle;

    /// <inheritdoc/>
    public ReadOnlySpan<byte> Held => CollectionsMarshal.AsSpan(_held);

    /// <inheritdoc/>
    public long Written { get; private set; }

    /// <summary>
    ///  Gets or sets whether the host watches what the machine sends, as a terminal shows it: while it does, the bytes
    ///  are kept for <see cref="TakeWatched"/> too, up to <see cref="WatchLimit"/> of them, beside going to the file or
    ///  being held. Setting it false forgets those not taken.
    /// </summary>
    public bool Watched
    {
        get => _watched is not null;
        set => _watched = value ? _watched ?? [] : null;
    }

    /// <summary>
    ///  Takes the bytes the machine sent since the last take while <see cref="Watched"/>.
    /// </summary>
    /// <returns>The bytes, empty when there are none or the host does not watch.</returns>
    public byte[] TakeWatched()
    {
        if (_watched is not { Count: > 0 } watched) { return []; }
        byte[] bytes = TextHasHighBit ? [.. watched.Select(ClearHighBit)] : [.. watched];
        watched.Clear();
        return bytes;
    }

    /// <summary>
    ///  Gets or sets whether the machine sends its text with bit 7 set, as an Apple II does: a text file, <c>TXT</c>,
    ///  and what the host watches then have it clear. A file of any other format has the bytes as they were sent.
    /// </summary>
    public bool TextHasHighBit { get; set; }

    /// <summary>
    ///  Gets what is held as a file of a format holds it.
    /// </summary>
    /// <param name="format">The format, such as <c>TXT</c>.</param>
    /// <returns>The bytes.</returns>
    internal ReadOnlySpan<byte> HeldAs(string format) => TextHasHighBit && format == TextFormat
        ? _held.Select(ClearHighBit).ToArray()
        : Held;

    private static byte ClearHighBit(byte value) => (byte)(value & 0x7F);

    /// <summary>
    ///  Gets or sets the far end of a serial port's line, which the host sends characters into, or null for a printer
    ///  or a port that takes none from the host.
    /// </summary>
    public ISerialInput? Input { get; set; }

    /// <summary>
    ///  Takes a byte the machine sends.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Send(byte value)
    {
        if (_watched is { Count: < WatchLimit } watched) { watched.Add(value); }
        _held.Add(value);
        if (_held.Count >= FlushThreshold) { Flush(); }
    }

    /// <summary>
    ///  Holds these bytes in place of what is held, for output that can't go on in another file from where a write failed.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <exception cref="InvalidOperationException">The device has a file that can be written.</exception>
    public void Restart(ReadOnlySpan<byte> bytes)
    {
        if (_file is not null) { throw new InvalidOperationException($"{Info.Name} sends to {_label}."); }
        _held.Clear();
        _held.AddRange(bytes);
    }

    /// <summary>
    ///  Sends what is held, and from now on what the machine sends, to a file.
    /// </summary>
    /// <param name="file">The file, which the device owns from now on.</param>
    /// <param name="label">What the host calls it, such as its path.</param>
    /// <param name="format">What it holds, such as <c>TXT</c>.</param>
    /// <exception cref="InvalidOperationException">The device already sends to a file.</exception>
    /// <exception cref="IOException">
    ///  What is held could not be written. The device is as it was, and the caller still owns the file.
    /// </exception>
    public void Attach(Stream file, string label, string format) =>
        Attach(file, label, format, heldAlreadyWritten: false);

    /// <summary>
    ///  Attaches a staged file that already contains everything the device held.
    /// </summary>
    /// <param name="file">The staged file, which the device owns from now on.</param>
    /// <param name="label">What the host calls it, such as its path.</param>
    /// <param name="format">What it holds, such as <c>TXT</c>.</param>
    internal void AttachStaged(Stream file, string label, string format) =>
        Attach(file, label, format, heldAlreadyWritten: true);

    private void Attach(Stream file, string label, string format, bool heldAlreadyWritten)
    {
        ArgumentNullException.ThrowIfNull(file);
        ArgumentException.ThrowIfNullOrEmpty(label);
        ArgumentNullException.ThrowIfNull(format);
        if (_label is not null) { throw new InvalidOperationException($"{Info.Name} already sends to {_label}."); }
        if (!heldAlreadyWritten && _held.Count != 0)
        {
            file.Write(HeldAs(format));
            file.Flush();
        }

        _file = file;
        _label = label;
        _format = format;
        _warning = null;
        Written = _held.Count;
        Release();
    }

    /// <summary>
    ///  Writes what is held to the file, if there is one that can be written.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A failure does not throw: it closes the file, becomes the media's warning, and leaves the bytes held.
    ///  </para>
    /// </remarks>
    public void Flush()
    {
        if (_file is not { } file || _held.Count == 0) { return; }
        try
        {
            file.Write(HeldAs(_format));
            file.Flush();
        }
        catch (IOException exception)
        {
            _warning = $"The file could not be written ({exception.Message.TrimEnd('.')}). What the machine sends is held until another file takes it.";
            Close(file);
            _file = null;
            return;
        }

        Written += _held.Count;
        Release();
    }

    /// <summary>
    ///  Records a post-commit problem that remains visible on the attached output.
    /// </summary>
    /// <param name="warning">The problem to surface.</param>
    internal void Notice(string warning)
    {
        ArgumentException.ThrowIfNullOrEmpty(warning);
        _notice = warning;
    }

    /// <summary>
    ///  Takes a successful-output cleanup notice, or returns null when there is none.
    /// </summary>
    /// <returns>The cleanup notice, or null.</returns>
    internal string? TakeNotice()
    {
        string? notice = _notice;
        _notice = null;
        return notice;
    }

    /// <summary>
    ///  Writes what is held to the file and closes it; from now on what the machine sends is held.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A file that could not be written before, whose failure is already the media's warning, is let go without
    ///   another try.
    ///  </para>
    /// </remarks>
    /// <exception cref="IOException">
    ///  The file could not take what is held. It is closed, but stays the media, with the failure as its warning, so
    ///  the failure shows; the bytes stay held, and another <see cref="Detach"/> lets the file go.
    /// </exception>
    public void Detach()
    {
        if (_label is null) { return; }
        bool failedBefore = _warning is not null;
        Flush();
        if (!failedBefore && _warning is { } failure) { throw new IOException(failure); }
        if (_file is { } file) { Close(file); }
        _file = null;
        _label = null;
        _format = "";
        _warning = null;
        Written = 0;
    }

    // Drops what a file took; a large store, as from a long time with no file, is let go.
    private void Release()
    {
        if (_held.Capacity > 2 * FlushThreshold) { _held = []; }
        else { _held.Clear(); }
    }

    // What was written was flushed, so closing loses nothing; a file that fails to close is let go all the same.
    private static void Close(Stream file)
    {
        try
        {
            file.Dispose();
        }
        catch (IOException)
        {
        }
    }
}
