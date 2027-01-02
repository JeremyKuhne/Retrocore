// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A dot matrix printer's job: the characters that it was sent, and its pages from them in a file's form.
/// </summary>
/// <remarks>
///  <para>
///   The characters are all kept. Pages that have come out are printed again from them, by another printer of the kind,
///   when a file is named, and its paper is moved between them as the printer's owner did (<see cref="AddMove"/>). The
///   printer calls <see cref="Add(byte)"/> and <see cref="Add(PrintedSheet)"/>.
///  </para>
///  <para>
///   The forms are those of <see cref="Formats"/>: a PDF with the dots, a Word document, plain text and the characters
///   as they were sent, which a file with any other extension gets too.
///  </para>
/// </remarks>
public sealed class PrinterJob : IPrintJob, IStateful
{
    private readonly OutputDevice _device;
    private readonly IReadOnlyList<PrinterFont> _fonts;
    private readonly IPagePrinter _printer;
    private readonly Func<Action<PrintedSheet>, IPagePrinter> _create;
    private readonly List<byte> _characters = [];

    // What the owner did with the paper, and after how many characters; the first are those up to the last job's end.
    private readonly List<(int At, PaperMove Move)> _moves = [];
    private int _earlierMoves;
    private readonly List<PaperWatch> _watches = [];

    private int _start;
    private int _saved;
    private int _sheets;
    private bool _isReplaying;
    private int _completed = -1;
    private bool _hasLast;
    private IPageForm? _next;
    private IPageForm? _form;
    private bool _isRaw;

    /// <summary>
    ///  Creates the first job of a printer.
    /// </summary>
    /// <param name="device">The printer's device.</param>
    /// <param name="fonts">
    ///  Its characters, by the numbers of its faces: none for one that is only sent dots, whose pages have no text for a
    ///  document or a text file.
    /// </param>
    /// <param name="printer">The printer.</param>
    /// <param name="create">Makes a printer like it, just turned on, whose sheets go where it is told.</param>
    public PrinterJob(
        OutputDevice device,
        IReadOnlyList<PrinterFont> fonts,
        IPagePrinter printer,
        Func<Action<PrintedSheet>, IPagePrinter> create)
    {
        ArgumentNullException.ThrowIfNull(device);
        ArgumentNullException.ThrowIfNull(fonts);
        ArgumentNullException.ThrowIfNull(printer);
        ArgumentNullException.ThrowIfNull(create);
        _device = device;
        _fonts = fonts;
        _printer = printer;
        _create = create;
    }

    /// <summary>
    ///  Gets the forms' extensions, the usual one first.
    /// </summary>
    public static IReadOnlyList<string> Formats { get; } = ["pdf", "docx", "txt", "prn"];

    /// <summary>
    ///  Gets whether documents have every line where it was printed. Without it, they have paragraphs.
    /// </summary>
    public bool KeepsLines { get; set; }

    /// <summary>
    ///  Gets or sets whether documents have the printer's fonts complete, and not only what their text uses of them.
    /// </summary>
    public bool EmbedsCompleteFonts { get; set; }

    /// <inheritdoc/>
    public bool IsPrinting => _printer.IsPrinting;

    /// <inheritdoc/>
    public ReadOnlySpan<byte> Unsaved => CollectionsMarshal.AsSpan(_characters)[_saved..];

    /// <summary>
    ///  Makes a file of what a printer is sent, with the last sheet as if it were taken out.
    /// </summary>
    /// <param name="characters">The characters.</param>
    /// <param name="format">The file's format.</param>
    /// <param name="fonts">The printer's characters, by the numbers of its faces.</param>
    /// <param name="keepsLines">Whether a document has every line where it was printed.</param>
    /// <param name="create">Makes the printer, whose sheets go where it is told.</param>
    /// <param name="embedsCompleteFonts">
    ///  Whether a document has the printer's fonts complete, and not only what its text uses of them.
    /// </param>
    /// <returns>The file.</returns>
    public static byte[] Convert(
        ReadOnlySpan<byte> characters,
        string format,
        IReadOnlyList<PrinterFont> fonts,
        bool keepsLines,
        Func<Action<PrintedSheet>, IPagePrinter> create,
        bool embedsCompleteFonts = false)
    {
        ArgumentNullException.ThrowIfNull(format);
        ArgumentNullException.ThrowIfNull(fonts);
        ArgumentNullException.ThrowIfNull(create);
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = create(sheets.Add);
        if (Form(format, printer.Paper, fonts, keepsLines, embedsCompleteFonts) is not { } form)
        {
            return characters.ToArray();
        }

        printer.Print(characters);
        printer.TakePaper();
        return form.TakeWith(sheets);
    }

    /// <summary>
    ///  Starts to look at the paper as it is printed on.
    /// </summary>
    /// <returns>What to look at, until it is stopped.</returns>
    public PaperWatch Watch()
    {
        PaperWatch watch = new(this, _printer, _sheets == 0 ? [] : PrintAgain().Take(_sheets));
        _watches.Add(watch);
        return watch;
    }

    /// <summary>
    ///  Has somebody look no more.
    /// </summary>
    /// <param name="watch">What they looked at.</param>
    internal void Forget(PaperWatch watch) => _watches.Remove(watch);

    /// <summary>
    ///  Adds a character that the printer is sent.
    /// </summary>
    /// <param name="character">The character.</param>
    public void Add(byte character)
    {
        _characters.Add(character);
        if (_isRaw) { _device.Send(character); }
    }

    /// <summary>
    ///  Adds what the printer's owner did with its paper, after the characters so far.
    /// </summary>
    /// <param name="move">What it was.</param>
    public void AddMove(PaperMove move)
    {
        if (_isReplaying) { return; }
        _moves.Add((_characters.Count, move));
        _completed = -1;
    }

    /// <summary>
    ///  Adds characters that say that the printer was reset. They are nothing to save by themselves.
    /// </summary>
    /// <param name="characters">The characters.</param>
    public void AddReset(ReadOnlySpan<byte> characters)
    {
        bool isSaved = _saved == _characters.Count;
        foreach (byte character in characters) { Add(character); }
        if (isSaved) { _saved = _characters.Count; }
    }

    /// <summary>
    ///  Adds a sheet that has come out.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    public void Add(PrintedSheet sheet)
    {
        _sheets++;
        _completed = -1;
        _hasLast = false;
        foreach (PaperWatch watch in _watches) { watch.Add(sheet); }
        if (_form is { } form)
        {
            form.Add(sheet);
            _device.Write(form.Take());
        }
    }

    /// <inheritdoc/>
    public bool IsRewritten(string format)
    {
        IPageForm? form = Form(format, _printer.Paper, _fonts, KeepsLines, EmbedsCompleteFonts);
        return form is { IsRewritten: true };
    }

    /// <inheritdoc/>
    public byte[] Save(string format)
    {
        _next = Form(format, _printer.Paper, _fonts, KeepsLines, EmbedsCompleteFonts);
        if (_next is not { } form) { return CollectionsMarshal.AsSpan(_characters)[_start..].ToArray(); }

        // The sheets that haven't come out are still to be added.
        foreach (PrintedSheet sheet in PrintAgain().Take(_sheets)) { form.Add(sheet); }
        return form.Take();
    }

    /// <inheritdoc/>
    public void Attach()
    {
        _form = _next;
        _isRaw = _next is null;
        _next = null;
        _completed = -1;
        _hasLast = false;
    }

    /// <inheritdoc/>
    public void Complete()
    {
        if (_form is { } form && _completed != _characters.Count)
        {
            _completed = _characters.Count;
            PrintedSheet[] sheets = [.. PrintAgain().Skip(_sheets)];

            // A line that was in the file can be gone, as when the printer is reset before it strikes it.
            if (sheets.Length != 0 || _hasLast) { _device.WriteLast(form.TakeWith(sheets)); }
            _hasLast = sheets.Length != 0;
        }
    }

    /// <inheritdoc/>
    public void Close(bool isSaved)
    {
        _form = null;
        _isRaw = false;
        if (isSaved) { _saved = _characters.Count; }
    }

    /// <inheritdoc/>
    public void StartNextPage() => _printer.StartNextPage();

    /// <inheritdoc/>
    public void End()
    {
        _printer.TakePaper();
        _completed = -1;
        _start = _saved = _characters.Count;
        _moves.Add((_start, PaperMove.TakePaper));
        _earlierMoves = _moves.Count;
        _sheets = 0;
        foreach (PaperWatch watch in _watches) { watch.Clear(); }
    }

    // Gets all of the job's sheets, with those that are still in the printer.
    private List<PrintedSheet> PrintAgain()
    {
        // The earlier jobs leave the printer in the modes that this one started in.
        List<PrintedSheet> sheets = [];
        ReadOnlySpan<byte> characters = CollectionsMarshal.AsSpan(_characters);
        IPagePrinter printer = _create(sheets.Add);
        int from = 0;
        for (int index = 0; index < _moves.Count; index++)
        {
            (int at, PaperMove move) = _moves[index];
            printer.Print(characters[from..at]);
            Do(move, printer);
            from = at;
            if (index + 1 == _earlierMoves) { sheets.Clear(); }
        }

        printer.Print(characters[from..]);
        printer.TakePaper();
        return sheets;
    }

    /// <summary>
    ///  Prints all that a save state kept again on the job's own printer, which is then as it was when the state was
    ///  saved: its modes, what it has gathered of a line, and its paper.
    /// </summary>
    /// <param name="takeLast">
    ///  What takes the last character, unless the paper was moved after it, or null for the printer's
    ///  <see cref="IPagePrinter.Print"/>.
    /// </param>
    public void Replay(Action<byte>? takeLast = null)
    {
        _isReplaying = true;
        _printer.StartsAtPerforation = false;
        _sheets = 0;
        ReadOnlySpan<byte> characters = CollectionsMarshal.AsSpan(_characters);
        int from = 0;
        for (int index = 0; index < _moves.Count; index++)
        {
            (int at, PaperMove move) = _moves[index];
            _printer.Print(characters[from..at]);
            Do(move, _printer);
            from = at;
            if (index + 1 == _earlierMoves)
            {
                _sheets = 0;
                foreach (PaperWatch watch in _watches) { watch.Clear(); }
            }
        }

        if (takeLast is not null && from < characters.Length)
        {
            _printer.Print(characters[from..^1]);
            takeLast(characters[^1]);
        }
        else
        {
            _printer.Print(characters[from..]);
        }

        _isReplaying = false;
    }

    // Changes when what WriteState writes does.
    ulong IStateful.StateLayout => 1;

    // Replay gives back the rest, but for what is of the device's file: a loaded machine's printer has none.
    void IStateful.WriteState(StateWriter writer)
    {
        writer.Text(_device.Info.Name);
        writer.Values(_characters);
        writer.Values(_moves);
        writer.Value(_earlierMoves);
        writer.Value(_start);
        writer.Value(_device.IsFileWhole ? _characters.Count : _saved);
    }

    void IStateful.ReadState(StateReader reader)
    {
        string? name = reader.Text();
        if (name != _device.Info.Name)
        {
            throw new SaveStateException($"The state has the printer {name}, and the machine has the {_device.Info.Name}.");
        }

        reader.Into(_characters);
        reader.Into(_moves);
        _earlierMoves = reader.Value<int>();
        _start = reader.Value<int>();
        _saved = reader.Value<int>();
    }

    private static void Do(PaperMove move, IPagePrinter printer)
    {
        switch (move)
        {
            case PaperMove.TakePaper: printer.TakePaper(); break;
            case PaperMove.StartNextPage: printer.StartNextPage(); break;
            case PaperMove.TearOff: printer.TearOff(); break;
            case PaperMove.StartAtPerforation: printer.StartsAtPerforation = true; break;
            case PaperMove.StartBelowPerforation: printer.StartsAtPerforation = false; break;
        }
    }

    private static IPageForm? Form(
        string format,
        PaperFormat paper,
        IReadOnlyList<PrinterFont> fonts,
        bool keepsLines,
        bool embedsCompleteFonts)
    {
        return format.ToUpperInvariant() switch
        {
            "PDF" => new PdfForm(),
            "DOCX" when fonts.Count > 0 => new WordForm(paper, fonts, keepsLines, embedsCompleteFonts),
            "TXT" when fonts.Count > 0 => new TextForm(),
            _ => null
        };
    }
}
