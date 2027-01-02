// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Hosting;
using System.Collections.Immutable;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The desktop app's own settings, its theme, zoom, pane opacity and media speeds, kept under <c>desktop</c> in
///  Retrocore's roaming <c>settings.json</c>, beside the settings the hosts share.
/// </summary>
/// <remarks>
///  <para>
///   The machines it shows are machine files, kept on this PC (<see cref="DesktopMachines"/>), as roaming settings hold
///   no paths; the <c>machine</c>, <c>machineState</c>, <c>recoveryId</c> and <c>setAside</c> it kept here before
///   machine files are not read, and go the next time it writes <c>desktop</c>.
///  </para>
/// </remarks>
internal sealed class DesktopSettings
{
    /// <summary>
    ///  The least zoom, in percent.
    /// </summary>
    internal const int MinimumZoom = 50;

    /// <summary>
    ///  The most zoom, in percent.
    /// </summary>
    internal const int MaximumZoom = 300;

    /// <summary>
    ///  The least opaque the side pane can be, in percent.
    /// </summary>
    internal const int MinimumPaneOpacity = 50;

    /// <summary>
    ///  How loud every machine is unless set, in percent.
    /// </summary>
    internal const int DefaultVolume = 50;

    /// <summary>
    ///  How opaque the side pane is unless set, in percent: just enough that the machine shows faintly through it.
    /// </summary>
    internal const int DefaultPaneOpacity = 95;

    private readonly string? _path;

    private DesktopSettings(string? path, string theme, int zoom, int paneOpacity, MediaSpeed tapeSpeed, MediaSpeed diskSpeed)
    {
        TapeSpeed = tapeSpeed;
        DiskSpeed = diskSpeed;
        _path = path;
        ThemeName = theme;
        Zoom = zoom;
        PaneOpacity = paneOpacity;
    }

    /// <summary>
    ///  Gets or sets the theme: <c>system</c>, <c>light</c> or <c>dark</c>.
    /// </summary>
    internal string ThemeName { get; set; }

    /// <summary>
    ///  Gets or sets the zoom, in percent.
    /// </summary>
    internal int Zoom { get; set; }

    /// <summary>
    ///  Gets the zooms offered, in percent, which the keys and the mouse wheel step through.
    /// </summary>
    internal static ImmutableArray<int> Zooms { get; } = [MinimumZoom, 75, 100, 125, 150, 175, 200, 250, MaximumZoom];

    /// <summary>
    ///  Gets the next zoom offered from the one now, which may be between two of them.
    /// </summary>
    /// <param name="larger">Whether to zoom in, not out.</param>
    /// <returns>The zoom, in percent; the one now at the last.</returns>
    internal int NextZoom(bool larger) => larger
        ? Zooms.FirstOrDefault(zoom => zoom > Zoom, Zoom)
        : Zooms.LastOrDefault(zoom => zoom < Zoom, Zoom);

    /// <summary>
    ///  Reads a zoom as typed, with or without its percent sign.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The zoom in percent, within the least and the most, or null when the text is not a number.</returns>
    internal static int? ReadZoom(string? text) =>
        double.TryParse(text?.Replace("%", "", StringComparison.Ordinal), NumberStyles.Float, CultureInfo.CurrentCulture, out double percent)
            && double.IsFinite(percent)
                ? (int)Math.Round(Math.Clamp(percent, MinimumZoom, MaximumZoom))
                : null;

    /// <summary>
    ///  Gets the zoom a key pressed with Ctrl goes to: = or + in, - out and 0 to 100%. Ctrl with Alt is AltGr, which
    ///  types characters on these keys on some keyboards.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="modifiers">The modifiers held.</param>
    /// <returns>The zoom, in percent, or null when the key does not zoom.</returns>
    internal int? ZoomFor(Key key, KeyModifiers modifiers) => (modifiers & (KeyModifiers.Control | KeyModifiers.Alt)) != KeyModifiers.Control
        ? null
        : key switch
        {
            Key.OemPlus or Key.Add => NextZoom(larger: true),
            Key.OemMinus or Key.Subtract => NextZoom(larger: false),
            Key.D0 or Key.NumPad0 => 100,
            _ => null,
        };

    /// <summary>
    ///  Gets the zoom as a scale.
    /// </summary>
    internal double Scale => Zoom / 100.0;

    /// <summary>
    ///  Gets or sets how opaque the side pane's background is, in percent, from
    ///  <see cref="MinimumPaneOpacity"/> to 100.
    /// </summary>
    internal int PaneOpacity { get; set; }

    /// <summary>
    ///  Gets or sets the tape speed preference.
    /// </summary>
    internal MediaSpeed TapeSpeed { get; set; }

    /// <summary>
    ///  Gets or sets whether a paste unthrottles the machine.
    /// </summary>
    internal bool FastPaste { get; set; }

    /// <summary>
    ///  Gets or sets the disk speed preference.
    /// </summary>
    internal MediaSpeed DiskSpeed { get; set; }

    /// <summary>
    ///  Gets or sets whether printing and serial sends unthrottle the machine.
    /// </summary>
    internal bool FastPrint { get; set; }

    /// <summary>
    ///  Gets or sets how loud every machine is, in percent.
    /// </summary>
    internal int Volume
    {
        get;
        set
        {
            field = value;
            VolumeChanged?.Invoke(this, EventArgs.Empty);
        }
    } = DefaultVolume;

    /// <summary>
    ///  Raised when <see cref="Volume"/> is set, by the status bar or the settings.
    /// </summary>
    internal event EventHandler? VolumeChanged;

    /// <summary>
    ///  Gets or sets whether game controllers are the machines' joysticks.
    /// </summary>
    internal bool Controllers { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the windows are drawn through a low-latency swap chain on Windows, from the next start.
    /// </summary>
    internal bool LowLatency { get; set; }

    /// <summary>
    ///  Gets or sets whether a running machine that is closed carries on from there the next time it is opened.
    /// </summary>
    internal bool KeepPlace { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the cheat sheet of a library's title opens beside the machine that starts it.
    /// </summary>
    internal bool CheatSheets { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the media library shows its titles by their pictures, and not as a list.
    /// </summary>
    internal bool Covers { get; set; }

    /// <summary>
    ///  Gets or sets whether the image explorer opens with its preview open, and not only its header.
    /// </summary>
    internal bool ExplorerPreview { get; set; }

    /// <summary>
    ///  Gets or sets whether the image explorer opens with its map open, and not only its header.
    /// </summary>
    internal bool ExplorerMap { get; set; }

    /// <summary>
    ///  Gets or sets whether the image explorer opens with what is known of the image.
    /// </summary>
    internal bool ExplorerInfo { get; set; }

    /// <summary>
    ///  Gets or sets whether a comparison shows both sides, and how.
    /// </summary>
    internal DiffLayout CompareLayout { get; set; }

    /// <summary>
    ///  Gets or sets whether a comparison hides the lines that are the same.
    /// </summary>
    internal bool CompareHidesSame { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether lines differ in a comparison that only have other spaces.
    /// </summary>
    internal bool CompareSpaces { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether a comparison shows lines that moved as such, and not as removed and added.
    /// </summary>
    internal bool CompareMoves { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the BASIC editor suggests as a word is typed.
    /// </summary>
    internal bool BasicSuggestions { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the image explorer's map opens with the selected sector's bytes beside it.
    /// </summary>
    internal bool ExplorerBytes { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether those bytes are under the map, and not beside it.
    /// </summary>
    internal bool ExplorerBytesBelow { get; set; }

    /// <summary>
    ///  Gets or sets whether those bytes and a file's are shown with the machine's characters, and not as ASCII.
    /// </summary>
    internal bool ExplorerMachineCharacters { get; set; }

    /// <summary>
    ///  Gets or sets whether the paper's window shows the edges with holes that a tractor feeds paper by.
    /// </summary>
    internal bool TractorEdges { get; set; }

    /// <summary>
    ///  Gets or sets how the machine's picture is sized and scaled.
    /// </summary>
    internal PictureScaling Scaling { get; set; }

    /// <summary>
    ///  Gets the machines, by key map name, whose pictures show their scan lines.
    /// </summary>
    internal HashSet<string> ScanLines { get; } = [];

    /// <summary>
    ///  Gets the machines, by key map name, whose pictures look as their liquid crystals did.
    /// </summary>
    internal HashSet<string> Crystals { get; } = [];

    /// <summary>
    ///  Gets or sets the contrast of the pictures in <see cref="Crystals"/>, from 0 to 100.
    /// </summary>
    internal int CrystalContrast { get; set; } = LiquidCrystal.DefaultContrast;

    /// <summary>
    ///  The narrowest that <see cref="Widths"/> makes a picture.
    /// </summary>
    internal const int MinimumWidth = 80;

    /// <summary>
    ///  The widest that <see cref="Widths"/> makes a picture.
    /// </summary>
    internal const int MaximumWidth = 120;

    /// <summary>
    ///  Gets how wide Authentic shows the pictures of machines, by key map name, as a percentage of the shape
    ///  <see cref="PictureShape"/> gives; a machine without one has 100.
    /// </summary>
    internal Dictionary<string, int> Widths { get; } = [];

    /// <summary>
    ///  Gets the masks of the machines, by key map name, whose pictures show one.
    /// </summary>
    internal Dictionary<string, PictureMask> Masks { get; } = [];

    /// <summary>
    ///  Reads a mask's name, as the settings and the command line have it.
    /// </summary>
    /// <param name="name">The name: <c>grille</c> or <c>shadow</c>.</param>
    /// <returns>The mask, or null for another name.</returns>
    internal static PictureMask? ReadMask(string? name) => name switch
    {
        "grille" => PictureMask.Grille,
        "shadow" => PictureMask.Shadow,
        _ => null
    };

    /// <summary>
    ///  Gets how the pictures of machines, by key map name, linger; a machine without one has none.
    /// </summary>
    internal Dictionary<string, PicturePersistence> Persistence { get; } = [];

    /// <summary>
    ///  Reads a persistence's name, as the settings and the command line have it.
    /// </summary>
    /// <param name="name">The name: <c>none</c>, <c>steady</c>, <c>short</c> or <c>long</c>.</param>
    /// <returns>The persistence, or null for another name.</returns>
    internal static PicturePersistence? ReadPersistence(string? name) => name switch
    {
        "none" => PicturePersistence.None,
        "steady" => PicturePersistence.Steady,
        "short" => PicturePersistence.Short,
        "long" => PicturePersistence.Long,
        _ => null
    };

    /// <summary>
    ///  Gets or sets how often the app looks for a newer version of itself.
    /// </summary>
    internal UpdateChecks UpdateChecks { get; set; }

    /// <summary>
    ///  Reads a scaling's name, as the settings and the command line have it.
    /// </summary>
    /// <param name="name">The name: <c>sharp</c>, <c>fit</c> or <c>authentic</c>.</param>
    /// <returns>The scaling, or null for another name.</returns>
    internal static PictureScaling? ReadScaling(string? name) => name switch
    {
        "sharp" => PictureScaling.Sharp,
        "fit" => PictureScaling.Fit,
        "authentic" => PictureScaling.Authentic,
        _ => null
    };

    /// <summary>
    ///  Gets the roaming settings file: <c>%APPDATA%\Retrocore\settings.json</c> on Windows, or the file
    ///  <c>RETROCORE_SETTINGS</c> names (<see cref="RetrocorePlaces.Settings"/>).
    /// </summary>
    internal static string DefaultPath => RetrocorePlaces.Current.Settings;

    /// <summary>
    ///  Reads the settings, or the defaults when there are none.
    /// </summary>
    /// <param name="path">The settings file, or null to keep them in memory only, as a smoke run does.</param>
    /// <returns>The settings.</returns>
    internal static DesktopSettings Load(string? path)
    {
        string theme = "system";
        int zoom = 100;
        int paneOpacity = DefaultPaneOpacity;
        int volume = DefaultVolume;
        bool controllers = true;
        bool lowLatency = false;
        bool keepPlace = true;
        bool cheatSheets = true;
        UpdateChecks updateChecks = UpdateChecks.Never;
        bool covers = false;
        bool explorerPreview = false;
        bool explorerMap = false;
        bool explorerBytes = true;
        bool explorerBytesBelow = false;
        bool explorerMachineCharacters = false;
        bool explorerInfo = false;
        DiffLayout compareLayout = DiffLayout.Both;
        bool compareHidesSame = true;
        bool compareSpaces = true;
        bool compareMoves = true;
        bool basicSuggestions = true;
        bool tractorEdges = false;
        bool fastPrint = false;
        PictureScaling scaling = PictureScaling.Authentic;
        string[] scanLines = [];
        string[] crystals = [];
        int contrast = LiquidCrystal.DefaultContrast;
        Dictionary<string, int> widths = [];
        Dictionary<string, PictureMask> masks = [];
        Dictionary<string, PicturePersistence> persistence = [];
        MediaSpeed tapeSpeed = MediaSpeed.Fast;
        bool fastPaste = false;
        MediaSpeed diskSpeed = MediaSpeed.Fast;
        if (path is not null && Read(path).Root?["desktop"] is JsonObject desktop)
        {
            if (desktop["theme"] is JsonValue themeValue && themeValue.GetValueKind() == JsonValueKind.String)
            {
                theme = themeValue.GetValue<string>();
            }

            // A number that is not a whole one in range, such as 1.5, keeps the default.
            if (desktop["zoom"] is JsonValue zoomValue && zoomValue.TryGetValue(out int zoomPercent))
            {
                zoom = zoomPercent;
            }

            if (desktop["paneOpacity"] is JsonValue opacityValue && opacityValue.TryGetValue(out int opacity))
            {
                paneOpacity = opacity;
            }

            if (desktop["volume"] is JsonValue volumeValue && volumeValue.TryGetValue(out int percent))
            {
                volume = percent;
            }

            if (desktop["controllers"] is JsonValue read && read.TryGetValue(out bool reads)) { controllers = reads; }

            if (desktop["lowLatency"] is JsonValue direct && direct.TryGetValue(out bool draws)) { lowLatency = draws; }

            if (desktop["keepPlace"] is JsonValue place && place.TryGetValue(out bool keeps)) { keepPlace = keeps; }

            if (desktop["cheatSheets"] is JsonValue sheets && sheets.TryGetValue(out bool opens))
            {
                cheatSheets = opens;
            }

            if (desktop["updateChecks"] is JsonValue checks
                && checks.TryGetValue(out string? often)
                && Enum.TryParse(often, ignoreCase: true, out UpdateChecks looks)
                && Enum.IsDefined(looks))
            {
                updateChecks = looks;
            }

            if (desktop["covers"] is JsonValue pictured && pictured.TryGetValue(out bool showsCovers))
            {
                covers = showsCovers;
            }

            if (desktop["explorerPreview"] is JsonValue previewed && previewed.TryGetValue(out bool showsPreview))
            {
                explorerPreview = showsPreview;
            }

            if (desktop["explorerMap"] is JsonValue mapped && mapped.TryGetValue(out bool showsMap))
            {
                explorerMap = showsMap;
            }

            if (desktop["explorerBytes"] is JsonValue bytes && bytes.TryGetValue(out bool showsBytes))
            {
                explorerBytes = showsBytes;
            }

            if (desktop["explorerBytesBelow"] is JsonValue below && below.TryGetValue(out bool isBelow))
            {
                explorerBytesBelow = isBelow;
            }

            if (desktop["explorerMachineCharacters"] is JsonValue glyphs && glyphs.TryGetValue(out bool isMachine))
            {
                explorerMachineCharacters = isMachine;
            }

            if (desktop["explorerInfo"] is JsonValue known && known.TryGetValue(out bool showsInfo))
            {
                explorerInfo = showsInfo;
            }

            if (desktop["compareLayout"] is JsonValue layout
                && layout.TryGetValue(out string? layoutName)
                && Enum.TryParse(layoutName, ignoreCase: true, out DiffLayout laidOut)
                && Enum.IsDefined(laidOut))
            {
                compareLayout = laidOut;
            }

            if (desktop["compareHidesSame"] is JsonValue hides && hides.TryGetValue(out bool hidesSame))
            {
                compareHidesSame = hidesSame;
            }

            if (desktop["compareSpaces"] is JsonValue spaces && spaces.TryGetValue(out bool countsSpaces))
            {
                compareSpaces = countsSpaces;
            }

            if (desktop["basicSuggestions"] is JsonValue suggestions && suggestions.TryGetValue(out bool suggests))
            {
                basicSuggestions = suggests;
            }

            if (desktop["compareMoves"] is JsonValue moves && moves.TryGetValue(out bool findsMoves))
            {
                compareMoves = findsMoves;
            }

            if (desktop["tractorEdges"] is JsonValue edges && edges.TryGetValue(out bool shows))
            {
                tractorEdges = shows;
            }

            if (desktop["scaling"] is JsonValue scalingValue && scalingValue.TryGetValue(out string? scalingName))
            {
                scaling = ReadScaling(scalingName) ?? scaling;
            }

            if (desktop["scanLines"] is JsonArray machines) { scanLines = Names(machines); }
            if (desktop["lcd"] is JsonArray panels) { crystals = Names(panels); }
            if (desktop["lcdContrast"] is JsonValue contrastValue && contrastValue.TryGetValue(out int dial))
            {
                contrast = dial;
            }

            if (desktop["pictureWidths"] is JsonObject adjusted)
            {
                foreach ((string machine, JsonNode? node) in adjusted)
                {
                    if (node is JsonValue value && value.TryGetValue(out int width) && width != 100)
                    {
                        widths[machine] = Math.Clamp(width, MinimumWidth, MaximumWidth);
                    }
                }
            }

            if (desktop["masks"] is JsonObject masked)
            {
                foreach ((string machine, JsonNode? node) in masked)
                {
                    if (node is JsonValue value && value.TryGetValue(out string? maskName) && ReadMask(maskName) is { } mask)
                    {
                        masks[machine] = mask;
                    }
                }
            }

            if (desktop["persistence"] is JsonObject lingering)
            {
                foreach ((string machine, JsonNode? node) in lingering)
                {
                    if (node is JsonValue value && value.TryGetValue(out string? name) && ReadPersistence(name) is { } kind and not PicturePersistence.None)
                    {
                        persistence[machine] = kind;
                    }
                }
            }

            if (desktop["fastDrives"] is JsonValue fastValue
                && fastValue.GetValueKind() is JsonValueKind.True or JsonValueKind.False)
            {
                tapeSpeed = diskSpeed = fastValue.GetValue<bool>() ? MediaSpeed.Fast : MediaSpeed.Normal;
            }

            MediaSpeed? savedTape = MediaSpeedPolicy.Read(desktop["tapeSpeed"]);
            fastPaste = MediaSpeedPolicy.Read(desktop["pasteSpeed"]) == MediaSpeed.Fast;
            MediaSpeed? savedDisk = MediaSpeedPolicy.Read(desktop["diskSpeed"]);
            fastPrint = MediaSpeedPolicy.Read(desktop["printSpeed"]) == MediaSpeed.Fast;
            tapeSpeed = savedTape ?? tapeSpeed;
            diskSpeed = savedDisk ?? diskSpeed;
            if ((savedTape is null && desktop["tapeSpeed"] is not null)
                || (savedDisk is null && desktop["diskSpeed"] is not null))
            {
                Console.Error.WriteLine("Invalid saved media speed; retaining the default or legacy speed.");
            }
        }

        DesktopSettings settings = new(
            path,
            theme is "light" or "dark" ? theme : "system",
            Math.Clamp(zoom, MinimumZoom, MaximumZoom),
            Math.Clamp(paneOpacity, MinimumPaneOpacity, 100),
            tapeSpeed,
            diskSpeed)
        {
            Volume = Math.Clamp(volume, 0, 100),
            FastPaste = fastPaste,
            Controllers = controllers,
            LowLatency = lowLatency,
            KeepPlace = keepPlace,
            CheatSheets = cheatSheets,
            UpdateChecks = updateChecks,
            Covers = covers,
            ExplorerPreview = explorerPreview,
            ExplorerMap = explorerMap,
            ExplorerBytes = explorerBytes,
            ExplorerBytesBelow = explorerBytesBelow,
            ExplorerMachineCharacters = explorerMachineCharacters,
            ExplorerInfo = explorerInfo,
            CompareLayout = compareLayout,
            CompareHidesSame = compareHidesSame,
            CompareSpaces = compareSpaces,
            CompareMoves = compareMoves,
            BasicSuggestions = basicSuggestions,
            TractorEdges = tractorEdges,
            FastPrint = fastPrint,
            Scaling = scaling,
            CrystalContrast = Math.Clamp(contrast, 0, 100),
        };

        settings.ScanLines.UnionWith(scanLines);
        settings.Crystals.UnionWith(crystals);
        foreach ((string machine, int width) in widths) { settings.Widths[machine] = width; }
        foreach ((string machine, PictureMask mask) in masks) { settings.Masks[machine] = mask; }
        foreach ((string name, PicturePersistence lingers) in persistence) { settings.Persistence[name] = lingers; }

        return settings;
    }

    // The strings in a list, which are all it should have.
    private static string[] Names(JsonArray list) =>
        [.. list.OfType<JsonValue>().Select(name => name.TryGetValue(out string? text) ? text : null).OfType<string>()];

    /// <summary>
    ///  Writes the settings, keeping everything else in the file as it was.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The file is shared with the other hosts and other copies of the app, so its read, merge and replace hold a
    ///   lock file beside it, and each write goes to a temporary file of its own that is moved over the settings, so
    ///   a failed write leaves them as they were. A file that is there but is not a settings object, such as one
    ///   broken by hand, is left for its owner to fix rather than replaced with these settings alone.
    ///  </para>
    /// </remarks>
    /// <returns>Whether the settings were written.</returns>
    internal bool Save()
    {
        if (_path is null) { return false; }
        try
        {
            if (Path.GetDirectoryName(_path) is { Length: > 0 } directory) { Directory.CreateDirectory(directory); }
            using FileStream? held = Hold(_path + ".lock");
            if (held is null) { return false; }
            (JsonObject? read, bool broken) = Read(_path);
            if (broken) { return false; }
            JsonObject root = read ?? [];
            JsonObject desktop = new()
            {
                ["theme"] = ThemeName,
                ["zoom"] = Zoom,
                ["paneOpacity"] = PaneOpacity,
                ["volume"] = Volume,
                ["controllers"] = Controllers,
                ["lowLatency"] = LowLatency,
                ["keepPlace"] = KeepPlace,
                ["cheatSheets"] = CheatSheets,
                ["updateChecks"] = UpdateChecks.ToString().ToLowerInvariant(),
                ["covers"] = Covers,
                ["explorerPreview"] = ExplorerPreview,
                ["explorerMap"] = ExplorerMap,
                ["explorerBytes"] = ExplorerBytes,
                ["explorerBytesBelow"] = ExplorerBytesBelow,
                ["explorerMachineCharacters"] = ExplorerMachineCharacters,
                ["explorerInfo"] = ExplorerInfo,
                ["compareLayout"] = CompareLayout.ToString().ToLowerInvariant(),
                ["compareHidesSame"] = CompareHidesSame,
                ["compareSpaces"] = CompareSpaces,
                ["compareMoves"] = CompareMoves,
                ["basicSuggestions"] = BasicSuggestions,
                ["tractorEdges"] = TractorEdges,
                ["scaling"] = Scaling switch
                {
                    PictureScaling.Fit => "fit",
                    PictureScaling.Authentic => "authentic",
                    _ => "sharp"
                },
                ["tapeSpeed"] = MediaSpeedPolicy.Name(TapeSpeed),
                ["pasteSpeed"] = FastPaste ? "fast" : "normal",
                ["diskSpeed"] = MediaSpeedPolicy.Name(DiskSpeed),
                ["printSpeed"] = FastPrint ? "fast" : "normal",
            };

            if (ScanLines.Count != 0)
            {
                desktop["scanLines"] = new JsonArray([.. ScanLines.Order(StringComparer.Ordinal).Select(name => (JsonNode)name)]);
            }

            if (Crystals.Count != 0)
            {
                desktop["lcd"] = new JsonArray([.. Crystals.Order(StringComparer.Ordinal).Select(name => (JsonNode)name)]);
            }

            if (CrystalContrast != LiquidCrystal.DefaultContrast) { desktop["lcdContrast"] = CrystalContrast; }

            if (Widths.Count != 0)
            {
                desktop["pictureWidths"] = new JsonObject(Widths.OrderBy(entry => entry.Key, StringComparer.Ordinal).Select(entry =>
                    KeyValuePair.Create(entry.Key, (JsonNode?)entry.Value)));
            }

            if (Masks.Count != 0)
            {
                JsonObject masks = [];
                foreach ((string machine, PictureMask mask) in Masks.OrderBy(entry => entry.Key, StringComparer.Ordinal))
                {
                    masks[machine] = mask == PictureMask.Grille ? "grille" : "shadow";
                }

                desktop["masks"] = masks;
            }

            if (Persistence.Count != 0)
            {
                desktop["persistence"] = new JsonObject(Persistence.OrderBy(entry => entry.Key, StringComparer.Ordinal).Select(entry => KeyValuePair.Create(
                    entry.Key,
                    (JsonNode?)(entry.Value switch
                    {
                        PicturePersistence.Steady => "steady",
                        PicturePersistence.Short => "short",
                        PicturePersistence.Long => "long",
                        _ => "none"
                    }))));
            }

            root["desktop"] = desktop;

            string temporary = $"{_path}.{Environment.ProcessId}.{Guid.NewGuid():N}.saving";
            try
            {
                File.WriteAllText(temporary, root.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
                File.Move(temporary, _path, overwrite: true);
            }
            finally
            {
                File.Delete(temporary);
            }

            return true;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // A setting that cannot be kept now is kept in memory: the app goes on, and the next change tries again.
            return false;
        }
    }

    // Takes the lock file, waiting a little for another copy of the app that holds it, or null when it stays held.
    private static FileStream? Hold(string path)
    {
        for (int attempt = 0; attempt < 20; attempt++)
        {
            try
            {
                return new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
            }
            catch (IOException)
            {
                Thread.Sleep(25);
            }
        }

        return null;
    }

    // Reads the file: its object, or null with Broken false when there is none, or null with Broken true when it is
    // there but is not a settings object or cannot be read, as when another program holds it or it may not be read.
    // Loading then keeps the defaults, and saving leaves the file alone.
    private static (JsonObject? Root, bool Broken) Read(string path)
    {
        if (!File.Exists(path)) { return (null, false); }
        try
        {
            return JsonNode.Parse(File.ReadAllText(path)) is JsonObject root ? (root, false) : (null, true);
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            // A file someone broke by hand is left for them to fix; the defaults hold until then.
            return (null, true);
        }
    }
}