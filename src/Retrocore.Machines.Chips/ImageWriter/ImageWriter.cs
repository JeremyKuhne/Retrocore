// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's ImageWriter: a serial dot matrix printer with a head of nine wires, for the Macintosh, the Lisa and the
///  Apple II family. Its pages go into a PDF file.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>Apple ImageWriter User's Manual, Part I: Reference</i> (030-0730-B): the control codes of its
///   chapters 4 and 5, with those that its appendix G says came with serial number 216001, the characters of appendix D
///   and the handshake of appendix F. A code that it doesn't have, such as the ImageWriter II's, is passed over with
///   the one character after its <c>ESC</c>.
///  </para>
///  <para>
///   <b>Switches</b> are as it leaves the factory: American, 66 lines a page, the eighth bit of text ignored, elite, no
///   line feed after a carriage return, 9600 baud and the handshake on DTR.
///  </para>
///  <para>
///   <b>The line.</b> What comes in waits in a 1K buffer (<see cref="Receive"/>) until the printer is free to take it.
///   Dots gather in a line, which a carriage return, a line feed, a form feed, a move to a vertical tab or a character
///   that doesn't fit in its 8 inches prints. The printer is then busy for as long as the head takes to pass over them:
///   the specifications' 120 characters a second at 10 to the inch, taken here as 960 columns of dots a second at every
///   pitch, and two passes for boldface. A line feed at 6 to the inch takes their 1/10 second. With it and the pause at
///   the line's end, a line of 80 characters takes the 1/72 minute that they give.
///  </para>
///  <para>
///   <b>The handshake</b> (appendix F): <see cref="IsReady"/>, the printer's DTR, goes off when fewer than 30
///   characters are free in the buffer, and comes back on with 100. The buffer drops what comes when it is full. The DTR
///   is off, too, from a DC3 character, after which the printer passes over everything up to a DC1.
///  </para>
///  <para>
///   <b>Where the manual doesn't say.</b> A character that ends exactly at the line's right end doesn't print it; the
///   next one does. Boldface's second strike is half a dot of a fixed pitch to the right, or a whole one of a
///   proportional pitch, whose dots are half as far apart. Pictures get it, too: the manual only speaks of characters,
///   but the driver of the Macintosh's System 4.1 turns it on for the pictures of its Faster quality. A
///   custom character that isn't loaded is a blank 8 dots wide. With the eighth bit recognized, a character that has it
///   and isn't a custom one prints nothing. <c>ESC 1</c> to <c>ESC 6</c> work in both proportional pitches, as a note
///   of chapter 4 and appendix G have it, though the chapter's table names only the elite one, and tabs in either count
///   10 to the inch, as the text says and a table doesn't. What follows a mistake in a list of tabs is text.
///  </para>
///  <para>
///   <b>Not modeled.</b> Paper doesn't run out, so the codes for its detector, <c>ESC O</c> and <c>ESC o</c>, do
///   nothing, and neither do those for the direction that the head prints in, <c>ESC &lt;</c> and <c>ESC &gt;</c>.
///   Whatever moves the paper prints the line first, whichever characters the switches have end one.
///  </para>
/// </remarks>
public sealed partial class ImageWriter
{
    /// <summary>
    ///  How many characters the buffer holds.
    /// </summary>
    public const int BufferSize = 1024;

    // The free characters below which DTR goes off, and from which it comes on.
    private const int BusyBelow = 30;
    private const int ReadyFrom = 100;

    private const int ColumnsPerSecond = 960;
    private const int FeedStepsPerSecond = 240;

    // The head's pause at a line's end, in parts of a second: 1/72 minute, less 80 characters and a line feed.
    private const int PausesPerSecond = 15;

    private readonly long _ticksPerSecond;
    private readonly Queue<byte> _buffer = new(BufferSize);
    private readonly PrinterPaper _paper;

    private long _now;
    private long _busyUntil;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="id">Its device's identifier, for a machine that can have more than one.</param>
    /// <param name="name">Its device's name.</param>
    /// <param name="controller">What drives it.</param>
    public ImageWriter(
        long ticksPerSecond,
        string id = "printer",
        string name = "ImageWriter",
        string controller = "the printer port")
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(ticksPerSecond, 1);
        _ticksPerSecond = ticksPerSecond;
        Device = new(
            id,
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = name,
                Description = "Apple ImageWriter dot matrix printer",
                Controller = controller,
                SaveFormats = ["pdf"],
                Operations = MediaOperations.Record | MediaOperations.Eject
            });

        PdfPageOutput pages = new(Device);
        _paper = new(ImageWriterPaper.Format, ImageWriterPaper.Start, ImageWriterPaper.Wires, pages.AddSheet);
        ResetForm();
        RestoreSettings();
    }

    /// <summary>
    ///  Gets the printer as a device, whose file takes the pages.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets whether the printer takes characters: its DTR output.
    /// </summary>
    public bool IsReady { get; private set; } = true;

    /// <summary>
    ///  Gets or sets what to call when <see cref="IsReady"/> changes.
    /// </summary>
    public Action? ReadyChanged { get; set; }

    /// <summary>
    ///  Takes a character from the line.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Receive(byte value)
    {
        if (_buffer.Count < BufferSize)
        {
            _buffer.Enqueue(value);
        }

        UpdateReady();
    }

    /// <summary>
    ///  Runs the printer for a time.
    /// </summary>
    /// <param name="ticks">The time.</param>
    public void Advance(long ticks)
    {
        _now += ticks;
        if (_buffer.Count == 0 && _repeats == 0)
        {
            if (_paper.HasFinishedSheet && _now - _busyUntil >= _ticksPerSecond)
            {
                _paper.TearOff();
            }

            return;
        }

        while (_busyUntil <= _now)
        {
            if (_repeats != 0) { Repeat(); }
            else if (_buffer.TryDequeue(out byte value)) { Take(value); }
            else { break; }
        }

        UpdateReady();
    }

    private void UpdateReady()
    {
        int free = BufferSize - _buffer.Count;
        bool isReady = _isSelected && free >= (IsReady ? BusyBelow : ReadyFrom);
        if (isReady != IsReady)
        {
            IsReady = isReady;
            ReadyChanged?.Invoke();
        }
    }

    // Has the printer busy for a time, after what it is busy with.
    private void Work(long count, int perSecond) =>
        _busyUntil = Math.Max(_busyUntil, _now) + (count * _ticksPerSecond / perSecond);
}
