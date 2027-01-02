// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Pascal;
using System.Diagnostics;
using System.Globalization;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// Pascal sources: line breakpoints and frames at their lines, through the compiler's listing.
//
// A source's listing is found by the source's name: HELLO.TEXT or hello.pas has HELLO.LST.TEXT, on a disk in a drive
// (read again when the disk changes, as when the Compiler writes it) or beside the source. The listing gives each
// line's segment, procedure and offset; a breakpoint there is a pascal breakpoint on the segment named as the listing
// names it.
internal sealed partial class DebugSession
{
    // The Pascal sources breakpoints are set in, each with its text when they were set, and the generation of the
    // disks' code files and listings they were bound with.
    private readonly Dictionary<string, string[]> _pascalSources = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly Dictionary<string, int> _pascalBound = [with(StringComparer.OrdinalIgnoreCase)];
    private long _pascalRefreshed;

    // The listing's line for each line of a source, for the listing and the text they were found from.
    private readonly Dictionary<string, (PascalListing Listing, string[] Text, int[] Lines)> _pascalLines = [with(StringComparer.OrdinalIgnoreCase)];

    private static bool IsPascalSource(string path)
    {
        string name = Path.GetFileName(path);
        return name.EndsWith(".pas", StringComparison.OrdinalIgnoreCase)
            || name.EndsWith(".pascal", StringComparison.OrdinalIgnoreCase)
            || (name.EndsWith(".text", StringComparison.OrdinalIgnoreCase) && !name.EndsWith(".lst.text", StringComparison.OrdinalIgnoreCase));
    }

    // A source's name without its extension, in capitals, as its listing's name starts.
    private static string SourceBase(string path)
    {
        string name = Path.GetFileName(path);
        int dot = name.LastIndexOf('.');
        return (dot > 0 ? name[..dot] : name).ToUpperInvariant();
    }

    /// <summary>
    ///  Answers setBreakpoints for a Pascal source: each line binds through the listing to its statement's p-code.
    /// </summary>
    /// <param name="args">The request.</param>
    /// <param name="path">The source's full path.</param>
    /// <returns>The response.</returns>
    private JsonObject PascalSourceBreakpoints(JsonObject args, string path)
    {
        _requested[path] = args;
        _pascalSources[path] = File.Exists(path) ? File.ReadAllLines(path) : [];
        string group = $"pascal\n{path.ToUpperInvariant()}";
        _pascalBreakpoints.RemoveAll(entry => entry.State.Line is { } line && string.Equals(line.Path, path, StringComparison.OrdinalIgnoreCase));
        (string Where, PascalListing Listing)? listing = _target is null ? null : ListingFor(path);
        _pascalBound[path] = Pascal?.Generation ?? 0;
        HashSet<string> kept = [];
        List<JsonObject> responses = [];
        foreach (JsonObject breakpoint in (args["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            int line = breakpoint.Int("line") ?? 0;
            BreakpointState state = State(group, line.ToString(CultureInfo.InvariantCulture), breakpoint, kept);
            state.Kind = "breakpoint";
            state.Line = new(path, line);
            state.Location = $"{Path.GetFileName(path)}:{line}";
            if (Bind(path, line, listing, state) is { } where) { _pascalBreakpoints.Add((where, state)); }

            state.Response = new JsonObject
            {
                ["id"] = state.Id,
                ["verified"] = state.Problem is null,
                ["line"] = line,
                ["source"] = new JsonObject { ["name"] = Path.GetFileName(path), ["path"] = path }
            };

            responses.Add(Describe(state, changed: false));
        }

        Forget(group, kept);
        return new JsonObject { ["breakpoints"] = responses.ToJsonArray() };
    }

    // Where a source line's breakpoint stops: its statement's first p-code, or null with the state saying why not.
    private PascalBreakpoint? Bind(string path, int line, (string Where, PascalListing Listing)? found, BreakpointState state)
    {
        if (_target is null)
        {
            state.Problem ??= "Binds when the machine launches.";
            return null;
        }

        if (Pascal is not { } pascal)
        {
            state.Problem ??= NoPascal;
            return null;
        }

        if (found is not { } listing)
        {
            state.Problem ??= $"No compiler listing for {Path.GetFileName(path)}: compile it with the listing "
                + $"{SourceBase(path)}.LST.TEXT, on a disk in a drive or beside the source.";

            return null;
        }

        string[] text = _pascalSources.GetValueOrDefault(path) ?? [];
        int[] lines = ListedLines(path, text, listing.Listing);
        int listed = line >= 1 && line <= lines.Length ? lines[line - 1] : text.Length == 0 ? line : 0;
        if (listing.Listing.Statement(listed) is not { } statement)
        {
            state.Problem ??= $"{Path.GetFileName(path)} has no code on line {line} in {listing.Where}.";
            return null;
        }

        if (line <= text.Length && !SameText(text[line - 1], statement.Text))
        {
            state.Problem ??= $"Line {listed} of {listing.Where} is not the source's line {line}: compile it again with a listing.";
            return null;
        }

        string? name = listing.Listing.SegmentName(statement.Segment) is { } named ? PascalListing.CodeName(named) : null;
        if (name is null && !pascal.NumbersSegments)
        {
            state.Problem ??= $"{listing.Where} does not have the heading that names line {line}'s segment.";
            return null;
        }

        int offset = name is null ? statement.Offset : pascal.FirstPcode(name, statement);
        state.Location = $"{Path.GetFileName(path)}:{line} ({name ?? statement.Segment.ToString(CultureInfo.InvariantCulture)}.{statement.Procedure}+${offset:X4})";
        return new PascalBreakpoint(name, pascal.NumbersSegments ? statement.Segment : null, statement.Procedure, offset);
    }

    // The listing's line for each line of a source, which differ after a USES of a library unit or an include.
    private int[] ListedLines(string path, string[] text, PascalListing listing)
    {
        if (!_pascalLines.TryGetValue(path, out (PascalListing Listing, string[] Text, int[] Lines) known)
            || known.Listing != listing
            || known.Text != text)
        {
            _pascalLines[path] = known = (listing, text, listing.LinesOf(text));
        }

        return known.Lines;
    }

    private static bool SameText(string source, string listed) =>
        string.Equals(source.TrimEnd(), listed.TrimEnd(), StringComparison.OrdinalIgnoreCase);

    // A source's listing: on a disk in a drive, or beside the source.
    private (string Where, PascalListing Listing)? ListingFor(string path)
    {
        string wanted = $"{SourceBase(path)}.LST.TEXT";
        foreach ((string File, PascalListing Listing) entry in Pascal?.Listings ?? [])
        {
            if (FileName(entry.File).Equals(wanted, StringComparison.OrdinalIgnoreCase) && Pascal?.ReadsListing(entry.Listing) == true)
            {
                return entry;
            }
        }

        string? directory = Path.GetDirectoryName(path);
        if (directory is null || !Directory.Exists(directory)) { return null; }

        HashSet<string> names =
        [
with(StringComparer.OrdinalIgnoreCase),             wanted, $"{SourceBase(path)}.LST", $"{SourceBase(path)}.LST.TXT"
        ];

        foreach (string file in Directory.EnumerateFiles(directory))
        {
            if (!names.Contains(Path.GetFileName(file))) { continue; }

            // A listing copied raw from a Pascal disk keeps the text file's format: its header page, DLE and NULs.
            byte[] data = File.ReadAllBytes(file);
            string text = Array.IndexOf(data, (byte)0) >= 0 ? PascalTextFile.Read(data) : Encoding.UTF8.GetString(data);
            PascalListing listing = PascalListing.Parse(text);
            if (listing.Lines.Count != 0 && Pascal?.ReadsListing(listing) != false)
            {
                return (Path.GetFileName(file), listing);
            }
        }

        return null;
    }

    // The name of a file on a Pascal disk, after its volume's.
    private static string FileName(string file) => file[(Math.Max(file.LastIndexOf(':'), file.LastIndexOf('/')) + 1)..];

    // Where a frame's p-code is in a source: the listing that compiles its segment, the listing's line, and the source's
    // path and line when a breakpoint's source has that listing.
    private (PascalListing Listing, PascalListingLine Line, (string Path, int Line)? Source)? PascalPlace(PascalFrame frame)
    {
        // Where a segment that isn't in memory starts isn't known, so neither is the offset from the procedure's entry.
        if (!frame.InMemory || Pascal is not { } pascal || pascal.SegmentName(frame) is not { } name) { return null; }

        // A caller goes on past its call, which can be where the next line's code starts.
        bool isCaller = PascalFrames() is [PascalFrame top, ..] && top.Mark != frame.Mark;
        int offset = isCaller ? Math.Max(frame.Offset - 1, 0) : frame.Offset;

        // Sources are kept once a breakpoint is set in them, so two can share a listing's name, as HELLO.PAS in two
        // folders, or one since deleted: the frame is in the one that still has the listing's line there.
        (PascalListing Listing, PascalListingLine Line, (string Path, int Line)? Source)? unsourced = null;
        foreach ((string path, string[] text) in _pascalSources)
        {
            if (ListingFor(path) is { } listing
                && pascal.SegmentIn(listing.Listing, frame, name) is { } segment
                && listing.Listing.LineAt(segment, frame.Procedure, offset) is { } line)
            {
                int index = Array.BinarySearch(ListedLines(path, text, listing.Listing), line.Line);
                if (index >= 0 && SameText(text[index], line.Text))
                {
                    return (listing.Listing, line, (path, index + 1));
                }

                unsourced ??= (listing.Listing, line, null);
            }
        }

        if (unsourced is not null) { return unsourced; }

        foreach ((_, PascalListing listing) in pascal.Listings)
        {
            if (pascal.SegmentIn(listing, frame, name) is { } segment
                && listing.LineAt(segment, frame.Procedure, offset) is { } line)
            {
                return (listing, line, null);
            }
        }

        return null;
    }

    // The variables a frame's listing names, of those the frame has: the outer block of a program or unit of version IV.0
    // has none, as its variables are apart. Globals are the outer block's, whose own place isn't known in IV.0 when a
    // unit's outer block isn't running, so the frame that uses them finds the listing there.
    private IEnumerable<PascalVariable> PascalNames(PascalFrame frame, PascalFrame? user = null)
    {
        IReadOnlyList<PascalVariable> named = user is not null && Pascal is { NumbersSegments: false }
            ? PascalPlace(user) is { } used ? used.Listing.Globals(used.Line.Segment) : []
            : PascalPlace(frame) is { } place ? place.Listing.Variables(place.Line.Segment, frame.Procedure) : [];

        return named.Where(variable => variable.IsArgument || variable.Word <= frame.Words);
    }

    // Binds the sources' breakpoints again once a disk changes, as when the Compiler writes a new listing.
    private void RefreshPascalSources()
    {
        if (_pascalSources.Count == 0 || Pascal is not { } pascal || Stopwatch.GetElapsedTime(_pascalRefreshed).TotalSeconds < 1)
        {
            return;
        }

        _pascalRefreshed = Stopwatch.GetTimestamp();
        pascal.Refresh();

        // Each source binds again once the disks have been read since it bound, by this look or another.
        foreach (string path in _pascalSources.Keys.ToArray())
        {
            if (_pascalBound.GetValueOrDefault(path) == pascal.Generation || !_requested.TryGetValue(path, out JsonObject? request))
            {
                continue;
            }

            foreach (JsonObject breakpoint in (PascalSourceBreakpoints(request, path)["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
            {
                Notify("breakpoint", new JsonObject
                {
                    ["reason"] = "changed", ["breakpoint"] = breakpoint.DeepClone()
                });
            }
        }
    }
}
