// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Shapes;
using Avalonia.Layout;
using Avalonia.Media;
using Path = Avalonia.Controls.Shapes.Path;

namespace Retrocore.Desktop;

/// <summary>
///  VS Code's icons, from its Codicon font, by the names the extension gives its views' icons, such as
///  <c>circuit-board</c>.
/// </summary>
internal static class Codicon
{
    private static readonly FontFamily s_font = new("avares://retrocore-desktop/Assets#codicon");

    private static readonly Dictionary<string, char> s_glyphs = new()
    {
        ["add"] = '\uEA60',
        ["arrow-down"] = '\uEA9A',
        ["arrow-left"] = '\uEA9B',
        ["arrow-right"] = '\uEA9C',
        ["arrow-up"] = '\uEAA1',
        ["check"] = '\uEAB2',
        ["checklist"] = '\uEAB3',
        ["chevron-down"] = '\uEAB4',
        ["chevron-right"] = '\uEAB6',
        ["chip"] = '\uEC19',
        ["circle-filled"] = '\uEA71',
        ["circle-outline"] = '\uEABC',
        ["circuit-board"] = '\uEABE',
        ["close"] = '\uEA76',
        ["cloud"] = '\uEBAA',
        ["database"] = '\uEACE',
        ["debug-pause"] = '\uEAD1',
        ["debug-restart"] = '\uEAD2',
        ["debug-stop"] = '\uEAD7',
        ["device-desktop"] = '\uEA7A',
        ["diff"] = '\uEAE1',
        ["discard"] = '\uEAE2',
        ["edit"] = '\uEA73',
        ["ellipsis"] = '\uEA7C',
        ["error"] = '\uEA87',
        ["extensions"] = '\uEAE6',
        ["file-binary"] = '\uEAE8',
        ["file"] = '\uEA7B',
        ["file-text"] = '\uEC5E',
        ["file-code"] = '\uEAE9',
        ["mute"] = '\uEB24',
        ["new-file"] = '\uEA7F',
        ["new-folder"] = '\uEA80',
        ["folder"] = '\uEA83',
        ["archive"] = '\uEA98',
        ["extract"] = '\uEBAC',
        ["file-zip"] = '\uEAEF',
        ["file-pdf"] = '\uEAEB',
        ["file-media"] = '\uEAEA',
        ["chevron-left"] = '\uEAB5',
        ["files"] = '\uEAF0',
        ["folder-opened"] = '\uEAF7',
        ["game"] = '\uEC17',
        ["gripper"] = '\uEB04',
        ["history"] = '\uEA82',
        ["info"] = '\uEA74',
        ["layout-panel"] = '\uEBF2',
        ["layout-panel-dock"] = '\uEC49',
        ["layout-sidebar-right"] = '\uEBF4',
        ["layout-sidebar-right-dock"] = '\uEC4B',
        ["library"] = '\uEB9C',
        ["lock"] = '\uEA75',
        ["output"] = '\uEB9D',
        ["play"] = '\uEB2C',
        ["plug"] = '\uEB2D',
        ["record"] = '\uEBA7',
        ["redo"] = '\uEBB0',
        ["refresh"] = '\uEB37',
        ["screen-full"] = '\uEB4C',
        ["search"] = '\uEA6D',
        ["save"] = '\uEB4B',
        ["save-as"] = '\uEB4A',
        ["server"] = '\uEB50',
        ["split-horizontal"] = '\uEB56',
        ["settings-gear"] = '\uEB51',
        ["symbol-text"] = '\uEA93',
        ["sync"] = '\uEA77',
        ["star-empty"] = '\uEA6A',
        ["star-full"] = '\uEB59',
        ["wand"] = '\uEBCF',
        ["triangle-down"] = '\uEB6E',
        ["trash"] = '\uEA81',
        ["whitespace"] = '\uEB7D',
        ["zoom-in"] = '\uEB81',
        ["zoom-out"] = '\uEB82',
        ["unmute"] = '\uEB75',
        ["unlock"] = '\uEB74',
        ["vm"] = '\uEA7A',
        ["warning"] = '\uEA6C',
    };

    /// <summary>
    ///  The icon that adds an image to a library: the library's books, cut away around the plus of the new file's icon.
    /// </summary>
    internal const string LibraryAdd = "library-add";

    // The ends of the names of the icons for a new one of something, and for opening one.
    private const string Adds = "-add";
    private const string Opens = "-open";

    /// <summary>
    ///  The name of the icon for a new machine: the font's monitor with the plus of its new-file.
    /// </summary>
    internal const string MachineAdd = "machine" + Adds;

    /// <summary>
    ///  The name of the icon for opening a machine file: the font's monitor with an arrow into it.
    /// </summary>
    internal const string MachineOpen = "machine" + Opens;

    /// <summary>
    ///  Gets the names of the icons for a new disk or tape, and for opening one.
    /// </summary>
    /// <param name="medium">The disk's or tape's own icon, such as <c>floppy-525</c>.</param>
    /// <returns>The two names.</returns>
    internal static (string New, string Open) ForMedium(string medium) => (medium + Adds, medium + Opens);

    // The books of the library's icons, whole.
    private const string Books = "M4.5,3.5 A1,1 0 0 0 3.5,2.5 H2.5 A1,1 0 0 0 1.5,3.5 V12.5 A1,1 0 0 0 2.5,13.5 H3.5 A1,1 0 0 0 4.5,12.5 "
        + "M4.5,3.5 A1,1 0 0 1 5.5,2.5 H6.5 A1,1 0 0 1 7.5,3.5 V12.5 A1,1 0 0 1 6.5,13.5 H5.5 A1,1 0 0 1 4.5,12.5 Z "
        + "M9.665,9 L8.37,3.82 A0.8,0.8 0 0 1 8.96,2.85 L10.31,2.51 A0.8,0.8 0 0 1 11.28,3.09 L12.7575,9";

    // The plus in its circle, as the font's new-file has it.
    private const string Plus = "M11.52 6.99Q10.29 6.99 9.25 7.6Q8.21 8.21 7.6 9.25Q6.99 10.29 6.99 11.52Q6.99 12.75 7.6 13.76"
        + "Q8.21 14.77 9.25 15.39Q10.29 16 11.52 16Q12.75 16 13.76 15.39Q14.77 14.77 15.39 13.76Q16 12.75 16 11.52"
        + "Q16 10.29 15.39 9.25Q14.77 8.21 13.76 7.6Q12.75 6.99 11.52 6.99ZM14.03 12H12V13.97Q12 14.19 11.87 14.35"
        + "Q11.73 14.51 11.52 14.51Q11.31 14.51 11.15 14.35Q10.99 14.19 10.99 13.97V12H9.01Q8.8 12 8.64 11.87"
        + "Q8.48 11.73 8.48 11.52Q8.48 11.31 8.64 11.15Q8.8 10.99 9.01 10.99H10.99V9.01Q10.99 8.8 11.15 8.64"
        + "Q11.31 8.48 11.52 8.48Q11.73 8.48 11.87 8.64Q12 8.8 12 9.01V10.99H14.03Q14.19 10.99 14.35 11.15"
        + "Q14.51 11.31 14.51 11.52Q14.51 11.73 14.35 11.87Q14.19 12 13.97 12Z";

    // The library's books with the plus.
    private static readonly Lazy<Geometry> s_libraryAdd = new(() => Over(Outline(Books), opens: false));

    private static readonly Dictionary<string, Geometry> s_composites = [];

    private static Pen Line => new(Brushes.Black, lineCap: PenLineCap.Round, lineJoin: PenLineJoin.Round);

    // One of the font's icons as a shape.
    private static Geometry Glyph(string name)
    {
        FormattedText glyph = Text(name, Brushes.Black, 16);
        return glyph.BuildGeometry(new Point((16 - glyph.Width) / 2, (16 - glyph.Height) / 2)) ?? new StreamGeometry();
    }

    // An outline as a shape, moved.
    private static Geometry Outline(string path, double x = 0, double y = 0)
    {
        StreamGeometry outline = StreamGeometry.Parse(path);
        outline.Transform = new TranslateTransform(x, y);
        return outline.GetWidenedGeometry(Line);
    }

    // An icon cut away in a circle, with the plus, or an arrow into it in a circle of the same size.
    private static GeometryGroup Over(Geometry under, bool opens)
    {
        Geometry over = opens
            ? new CombinedGeometry(
                GeometryCombineMode.Exclude,
                new EllipseGeometry(new Rect(7, 7, 9, 9)),
                StreamGeometry.Parse("M13.4,13.4 L9.7,9.7 M12.8,9.7 H9.7 V12.8").GetWidenedGeometry(Line))
            : StreamGeometry.Parse(Plus);

        // The font cuts the page away in a circle a pixel larger than the plus's.
        GeometryGroup drawn = new() { FillRule = FillRule.EvenOdd };
        drawn.Children.Add(new CombinedGeometry(GeometryCombineMode.Exclude, under, new EllipseGeometry(new Rect(6, 6, 11, 11))));
        drawn.Children.Add(over);
        return drawn;
    }

    // An icon made of others, filled, or null for one that isn't.
    private static Geometry? Composite(string name)
    {
        if (name == LibraryAdd) { return s_libraryAdd.Value; }
        if (s_composites.TryGetValue(name, out Geometry? made)) { return made; }
        if (Under(name) is not { } under) { return null; }
        return s_composites[name] = Over(under(), opens: name.EndsWith(Opens, StringComparison.Ordinal));
    }

    // What a New or Open icon goes over, or null for another icon.
    private static Func<Geometry>? Under(string name)
    {
        int dash = name.LastIndexOf('-');
        return dash > 0 && name[dash..] is Adds or Opens ? s_under.GetValueOrDefault(name[..dash]) : null;
    }

    // VS Code's font has no floppy disk either, but for Save, and no cassette, so these are drawn as its outlines are, one pixel wide on
    // the same grid: each disk with its label up and the end that goes in the drive down.
    private static readonly Dictionary<string, string> s_outlines = new()
    {
        // The jacket with its write-enable notch, the hub, and the head slot.
        ["floppy-525"] = "M2.5,1.5 H13.5 A1,1 0 0 1 14.5,2.5 V4.5 H13.5 V6.5 H14.5 V13.5 A1,1 0 0 1 13.5,14.5 H2.5 "
            + "A1,1 0 0 1 1.5,13.5 V2.5 A1,1 0 0 1 2.5,1.5 Z M6,7.5 A2,2 0 1 0 10,7.5 A2,2 0 1 0 6,7.5 Z M8,11.3 V12.8",

        // The jacket, larger than the grid's others, with its label, a smaller hub, and the head slot.
        ["floppy-8"] = "M1.5,0.5 H14.5 A1,1 0 0 1 15.5,1.5 V14.5 A1,1 0 0 1 14.5,15.5 H1.5 A1,1 0 0 1 0.5,14.5 V1.5 A1,1 0 0 1 1.5,0.5 Z "
            + "M3.5,0.5 V3.5 H12.5 V0.5 M6.5,8 A1.5,1.5 0 1 0 9.5,8 A1.5,1.5 0 1 0 6.5,8 Z M8,11.3 V13.8",

        // The shell with its cut corner, the label, and the shutter with its window.
        ["floppy-35"] = "M2.5,1.5 H13.5 A1,1 0 0 1 14.5,2.5 V13.5 A1,1 0 0 1 13.5,14.5 H3.5 L1.5,12.5 V2.5 A1,1 0 0 1 2.5,1.5 Z "
            + "M3.5,1.5 V7.5 H12.5 V1.5 M4.5,14.5 V10.5 H11.5 V14.5 M6.5,12 V13",

        // The shell, the two reels with the tape between them, and the raised part over the heads.
        ["cassette"] = "M1.5,3.5 H14.5 A1,1 0 0 1 15.5,4.5 V11.5 A1,1 0 0 1 14.5,12.5 H1.5 A1,1 0 0 1 0.5,11.5 V4.5 A1,1 0 0 1 1.5,3.5 Z "
            + "M3,7.25 A1.75,1.75 0 1 0 6.5,7.25 A1.75,1.75 0 1 0 3,7.25 Z M9.5,7.25 A1.75,1.75 0 1 0 13,7.25 A1.75,1.75 0 1 0 9.5,7.25 Z "
            + "M4.75,9 H11.25 M3,12.5 L4,10.75 H12 L13,12.5",

        // The shell with its label, and the edge connector's contacts.
        ["cartridge"] = "M2.5,1.5 H13.5 V11.5 H11.5 V14.5 H4.5 V11.5 H2.5 Z M4.5,4.5 H11.5 V8.5 H4.5 Z M6.5,12.5 V14.5 M9.5,12.5 V14.5",

        // Images in no title: two loose disks, the front one whole with its hub and head slot, and the back one's top and right edges.
        ["untitled"] = "M4.5,2.5 V2 A1,1 0 0 1 5.5,1.5 H13.5 A1,1 0 0 1 14.5,2.5 V10.5 A1,1 0 0 1 13.5,11.5 H13 "
            + "M1.5,5.5 A1,1 0 0 1 2.5,4.5 H10.5 A1,1 0 0 1 11.5,5.5 V13.5 A1,1 0 0 1 10.5,14.5 H2.5 A1,1 0 0 1 1.5,13.5 Z "
            + "M5,8.5 A1.5,1.5 0 1 0 8,8.5 A1.5,1.5 0 1 0 5,8.5 Z M6.5,12 V14.5",

        // Files and the disks they are on: a folder, with a disk over its corner.
        ["folder-disk"] = "M6.5,12.5 H2.5 A1,1 0 0 1 1.5,11.5 V3.5 A1,1 0 0 1 2.5,2.5 H6 L7.5,4.5 H13.5 A1,1 0 0 1 14.5,5.5 V6.5 "
            + "M9.5,8.5 H14.5 A1,1 0 0 1 15.5,9.5 V14.5 A1,1 0 0 1 14.5,15.5 H9.5 A1,1 0 0 1 8.5,14.5 V9.5 A1,1 0 0 1 9.5,8.5 Z "
            + "M10.5,8.5 V10.5 H13.5 V8.5 M10.5,15.5 V13.5 H13.5 V15.5",

        // Bytes in hex: "0x", as tall as the font's own letters allow.
        ["hex"] = "M4.5,4.5 A2,2 0 0 1 6.5,6.5 V9.5 A2,2 0 0 1 2.5,9.5 V6.5 A2,2 0 0 1 4.5,4.5 Z M9.5,7.5 L13.5,11.5 M13.5,7.5 L9.5,11.5",

        // VS Code has no eject icon, so it is drawn in the Codicons' style, a rounded triangle over a line; the extension's
        // eject-light.svg and eject-dark.svg have the same path.
        ["eject"] = "M2.08,9.46 Q1.3,10.5 2.6,10.5 H13.4 Q14.7,10.5 13.92,9.46 L8.78,2.64 Q8,1.6 7.22,2.64 Z M2.5,13.5 H13.5",

        // A tape's rewind key: two of the play key's triangles turned left, the second's point on the first's side.
        ["rewind"] = "M6.49,2.86 Q7.5,2.05 7.5,3.35 V12.65 Q7.5,13.95 6.49,13.14 L1.11,8.81 Q0.1,8 1.11,7.19 Z "
            + "M13.49,2.86 Q14.5,2.05 14.5,3.35 V12.65 Q14.5,13.95 13.49,13.14 L8.11,8.81 Q7.1,8 8.11,7.19 Z",

        // A library of machines: two books that touch and one that leans on them, cut away around a computer whose side goes on from the second's.
        ["library-computer"] = "M4.5,3.5 A1,1 0 0 0 3.5,2.5 H2.5 A1,1 0 0 0 1.5,3.5 V12.5 A1,1 0 0 0 2.5,13.5 H3.5 A1,1 0 0 0 4.5,12.5 "
            + "M5.75,13.5 H5.5 A1,1 0 0 1 4.5,12.5 V3.5 A1,1 0 0 1 5.5,2.5 H6.5 A1,1 0 0 1 7.5,3.5 V5.9 "
            + "M8.815,5.6 L8.37,3.82 A0.8,0.8 0 0 1 8.96,2.85 L10.31,2.51 A0.8,0.8 0 0 1 11.28,3.09 L11.9075,5.6 "
            + "M8.5,7.5 H14.5 A1,1 0 0 1 15.5,8.5 V12.5 A1,1 0 0 1 14.5,13.5 H8.5 A1,1 0 0 1 7.5,12.5 V8.5 A1,1 0 0 1 8.5,7.5 Z "
            + "M9.75,15.5 H13.25",

        // A chip on its side with its notch, which the library's has with fewer legs, as it is smaller.
        ["rom"] = "M2.5,4.5 H13.5 A1,1 0 0 1 14.5,5.5 V6.5 A1.5,1.5 0 0 0 14.5,9.5 V10.5 A1,1 0 0 1 13.5,11.5 H2.5 "
            + "A1,1 0 0 1 1.5,10.5 V5.5 A1,1 0 0 1 2.5,4.5 Z M3.5,4.5 V2.5 M3.5,11.5 V13.5 M6.5,4.5 V2.5 M6.5,11.5 V13.5 "
            + "M9.5,4.5 V2.5 M9.5,11.5 V13.5 M12.5,4.5 V2.5 M12.5,11.5 V13.5",

        // The library books with a ROM chip in front.
        ["library-rom"] = "M4.5,3.5 A1,1 0 0 0 3.5,2.5 H2.5 A1,1 0 0 0 1.5,3.5 V12.5 A1,1 0 0 0 2.5,13.5 H3.5 A1,1 0 0 0 4.5,12.5 "
            + "M5.75,13.5 H5.5 A1,1 0 0 1 4.5,12.5 V3.5 A1,1 0 0 1 5.5,2.5 H6.5 A1,1 0 0 1 7.5,3.5 V6.9 "
            + "M8.765,5.4 L8.37,3.82 A0.8,0.8 0 0 1 8.96,2.85 L10.31,2.51 A0.8,0.8 0 0 1 11.28,3.09 L11.8575,5.4 "
            + "M8.5,8.5 H14.5 A1,1 0 0 1 15.5,9.5 V10 A1,1 0 0 0 15.5,12 V12.5 A1,1 0 0 1 14.5,13.5 H8.5 A1,1 0 0 1 7.5,12.5 "
            + "V9.5 A1,1 0 0 1 8.5,8.5 Z M9.5,8.5 V7 M9.5,13.5 V15 M11.5,8.5 V7 M11.5,13.5 V15 M13.5,8.5 V7 M13.5,13.5 V15",

        // A library of disks: the same books, cut away around a 3½-inch disk whose side goes on from the second's too.
        ["library-disk"] = "M4.5,3.5 A1,1 0 0 0 3.5,2.5 H2.5 A1,1 0 0 0 1.5,3.5 V12.5 A1,1 0 0 0 2.5,13.5 H3.5 A1,1 0 0 0 4.5,12.5 "
            + "M5.75,13.5 H5.5 A1,1 0 0 1 4.5,12.5 V3.5 A1,1 0 0 1 5.5,2.5 H6.5 A1,1 0 0 1 7.5,3.5 V5.9 "
            + "M8.815,5.6 L8.37,3.82 A0.8,0.8 0 0 1 8.96,2.85 L10.31,2.51 A0.8,0.8 0 0 1 11.28,3.09 L11.9075,5.6 "
            + "M8.5,7.5 H14.5 A1,1 0 0 1 15.5,8.5 V14.5 A1,1 0 0 1 14.5,15.5 H9 L7.5,14 V8.5 A1,1 0 0 1 8.5,7.5 Z "
            + "M9.5,7.5 V10.5 H13.5 V7.5 M9.5,15.5 V13 H13.5 V15.5",

        // A dot matrix printer: the case with its light and the platen's knob, and the paper in it with its holes and two lines.
        ["printer"] = "M1.5,10.5 H13.5 A1,1 0 0 1 14.5,11.5 V13.5 A1,1 0 0 1 13.5,14.5 H1.5 A1,1 0 0 1 0.5,13.5 V11.5 A1,1 0 0 1 1.5,10.5 Z "
            + "M2.5,10.5 V1.5 H12.5 V10.5 M4.25,3.5 h0.01 M4.25,6 h0.01 M4.25,8.5 h0.01 "
            + "M10.75,3.5 h0.01 M10.75,6 h0.01 M10.75,8.5 h0.01 M6.25,4 H8.75 M6.25,6 H8.75 M11.5,12.5 H12 M15.5,11.5 V13.5",

        // Fanfold paper: a sheet with its holes and two lines, and the edges of two more, a little to the left and right.
        ["printer-paper"] = "M2.5,1.5 H13.5 V10.5 H2.5 Z M4.5,3.5 h0.01 M4.5,6 h0.01 M4.5,8.5 h0.01 "
            + "M11.5,3.5 h0.01 M11.5,6 h0.01 M11.5,8.5 h0.01 M6.5,4 H9.5 M6.5,6 H9.5 M2.25,12.5 H13.25 M2.75,14.5 H13.75",

        // A line with an arrow to it from above and from below.
        ["press-lines"] = "M2.5,8.5 H14.5 M8.5,1.5 V5.5 M6.5,3.5 L8.5,5.5 L10.5,3.5 M8.5,15.5 V11.5 M6.5,13.5 L8.5,11.5 L10.5,13.5",

        // Three lines, the top one with a band of its own behind it, and an arrow that goes up to it from the last.
        ["moves"] = "M8.5,3.5 H14.5 M8.5,8.5 H14.5 M8.5,13.5 H14.5 M6,13.5 H3.5 A2,2 0 0 1 1.5,11.5 V5.5 A2,2 0 0 1 3.5,3.5 H6 M4,1.5 L6,3.5 L4,5.5",

        // A BASIC program to edit: numbered lines, the last two cut short by a pencil.
        ["basic-edit"] = "M1.5,3.5 H3 M5.5,3.5 H13.5 M1.5,7.5 H3 M5.5,7.5 H8.5 M1.5,11.5 H3 M5.5,11.5 H6 "
            + "M8.5,12 L13,7.5 A1.06,1.06 0 0 1 14.5,9 L10,13.5 L8,14 Z",

        // A keyboard with fewer and larger keys than the Codicon's, which blur in the status bar.
        ["keyboard"] = "M3,3.5 H13 A1.5,1.5 0 0 1 14.5,5 V11 A1.5,1.5 0 0 1 13,12.5 H3 A1.5,1.5 0 0 1 1.5,11 V5 A1.5,1.5 0 0 1 3,3.5 Z "
            + "M4,6.5 H5.5 M7.25,6.5 H8.75 M10.5,6.5 H12 M4.5,9.5 H11.5",
    };

    // What New and Open go over, by the start of their icons' names: the machine, and what a drive takes.
    private static readonly Dictionary<string, Func<Geometry>> s_under = new()
    {
        ["machine"] = () => Glyph("vm"),
        ["database"] = () => Glyph("database"),

        // Moved a little where the circle would cover what tells it from another, by how it looks at its real size rather
        // than by the grid: the 5¼-inch disk's head slot is one more to the left than its hub.
        ["floppy-525"] = () => Outline(
            "M2.5,1.5 H13.5 A1,1 0 0 1 14.5,2.5 V4.5 H13.5 V6.5 H14.5 V13.5 A1,1 0 0 1 13.5,14.5 H2.5 "
                + "A1,1 0 0 1 1.5,13.5 V2.5 A1,1 0 0 1 2.5,1.5 Z M6,7.5 A2,2 0 1 0 10,7.5 A2,2 0 1 0 6,7.5 Z M7,11.3 V12.8",
            x: -1),
        ["floppy-35"] = () => Outline(s_outlines["floppy-35"], x: -1),
        ["cartridge"] = () => Outline(s_outlines["cartridge"], x: -1),
        ["cassette"] = () => Outline(s_outlines["cassette"], y: -2),

        // Without the corner that would show past the circle.
        ["floppy-8"] = () => Outline(
            "M15.5,8 V1.5 A1,1 0 0 0 14.5,0.5 H1.5 A1,1 0 0 0 0.5,1.5 V14.5 A1,1 0 0 0 1.5,15.5 H9 "
                + "M3.5,0.5 V3.5 H12.5 V0.5 M6.5,8 A1.5,1.5 0 1 0 9.5,8 A1.5,1.5 0 1 0 6.5,8 Z"),
    };

    /// <summary>
    ///  Gets whether there is an icon of a name.
    /// </summary>
    /// <param name="name">The icon's name, such as <c>save</c>.</param>
    /// <returns>True when <see cref="Create"/> draws it.</returns>
    internal static bool Has(string name) => name == LibraryAdd || Under(name) is not null || s_outlines.ContainsKey(name) || s_glyphs.ContainsKey(name);

    /// <summary>
    ///  Creates an icon, coloured from the theme or with a colour of its own.
    /// </summary>
    /// <param name="name">The icon's name, such as <c>save</c>.</param>
    /// <param name="colour">The theme resource it is coloured from, such as <see cref="Palette.Icon"/>.</param>
    /// <param name="size">Its size, 16 as in VS Code's trees.</param>
    /// <returns>The icon.</returns>
    internal static Control Create(string name, string colour = Palette.Icon, double size = 16)
    {
        if (Composite(name) is { } composite)
        {
            Path filled = new()
            {
                Data = composite,
                Width = size,
                Height = size,
                Stretch = Stretch.None,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                RenderTransformOrigin = RelativePoint.TopLeft,
                RenderTransform = size == 16 ? null : new ScaleTransform(size / 16, size / 16),
            };

            return filled.Themed(Shape.FillProperty, colour);
        }

        if (s_outlines.TryGetValue(name, out string? outline))
        {
            Path drawn = new()
            {
                Data = StreamGeometry.Parse(outline),
                StrokeThickness = 1,
                StrokeJoin = PenLineJoin.Round,
                StrokeLineCap = PenLineCap.Round,
                Width = size,
                Height = size,
                Stretch = Stretch.None,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                RenderTransformOrigin = RelativePoint.TopLeft,
                RenderTransform = size == 16 ? null : new ScaleTransform(size / 16, size / 16),
                IsHitTestVisible = false,
                Tag = name,
            };

            return drawn.Themed(Shape.StrokeProperty, colour);
        }

        return new TextBlock
        {
            Text = s_glyphs.TryGetValue(name, out char glyph) ? glyph.ToString() : "",
            FontFamily = s_font,
            FontSize = size,
            LineHeight = size,
            Width = size,
            Height = size,
            TextAlignment = TextAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
            IsHitTestVisible = false,
        }.Themed(TextBlock.ForegroundProperty, colour);
    }

    /// <summary>
    ///  Draws an icon to fill a square.
    /// </summary>
    /// <param name="context">Where to draw it, from its origin.</param>
    /// <param name="name">The icon's name, one of the font's or the outlines'.</param>
    /// <param name="brush">Its colour.</param>
    /// <param name="size">Its size.</param>
    internal static void Draw(DrawingContext context, string name, IBrush brush, double size)
    {
        if (s_outlines.TryGetValue(name, out string? outline))
        {
            Pen pen = new(brush, lineCap: PenLineCap.Round, lineJoin: PenLineJoin.Round);
            using (context.PushTransform(Matrix.CreateScale(size / 16, size / 16)))
            {
                context.DrawGeometry(brush: null, pen, StreamGeometry.Parse(outline));
            }

            return;
        }

        if (Composite(name) is { } composite)
        {
            using (context.PushTransform(Matrix.CreateScale(size / 16, size / 16)))
            {
                context.DrawGeometry(brush, pen: null, composite);
            }

            return;
        }

        // As a shape: text would be smoothed for a screen's subpixels, which leaves black where the icon is clear.
        FormattedText glyph = Text(name, brush, size);
        if (glyph.BuildGeometry(new Point((size - glyph.Width) / 2, (size - glyph.Height) / 2)) is { } shape)
        {
            context.DrawGeometry(brush, pen: null, shape);
        }
    }

    /// <summary>
    ///  Gets one of the font's icons as text to draw.
    /// </summary>
    /// <param name="name">The icon's name.</param>
    /// <param name="brush">Its colour.</param>
    /// <param name="size">Its size.</param>
    /// <returns>The text.</returns>
    internal static FormattedText Text(string name, IBrush brush, double size) => new(
        s_glyphs[name].ToString(), CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(s_font), size, brush);

    /// <summary>
    ///  Recolours an icon <see cref="Create"/> made.
    /// </summary>
    /// <param name="icon">The icon.</param>
    /// <param name="colour">The theme resource it is coloured from.</param>
    internal static void Recolour(Control icon, string colour)
    {
        if (icon is Path path)
        {
            // Only the outlines are tagged.
            path.Themed(path.Tag is null ? Shape.FillProperty : Shape.StrokeProperty, colour);
        }
        else
        {
            icon.Themed(TextBlock.ForegroundProperty, colour);
        }
    }

    /// <summary>
    ///  The space an icon takes beside a label, as in VS Code's trees.
    /// </summary>
    internal static Thickness Gap => new(0, 0, 6, 0);
}