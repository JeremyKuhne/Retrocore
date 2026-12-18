// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Isa;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

/// <summary>
///  What a person or agent knows about a program that following its code does not show, for
///  <see cref="DisassembleCommand"/>.
/// </summary>
/// <remarks>
///  <para>
///   A JSON file, each address a string such as <c>"$0812"</c> or a number:
///  </para>
///  <code>
///  {
///    "entries": ["$0A10"],
///    "data": [{ "start": "$0F00", "end": "$0F3F" }, { "start": "$0E00", "length": 16 }],
///    "names": { "$0812": "ReadImage", "$F0": "Pointer" },
///    "comments": { "$0812": "Reads the master image." },
///    "noReturn": ["$0900"],
///    "inline": { "$0950": 2, "$0960": "zero" },
///    "vectors": false
///  }
///  </code>
///  <para>
///   <c>entries</c> are more places code starts. <c>data</c> ranges, their ends included, are never code.
///   <c>names</c> inside the program are labels and outside it equates, and win over the sources' names.
///   <c>comments</c> go above their address. <c>noReturn</c> subroutines never return to their caller, and
///   <c>inline</c> ones are followed by that many bytes, or by a zero-terminated string, before execution goes on.
///   <c>vectors</c> false leaves out the CPU's vectors and restarts as entry points.
///   <c>modes</c> maps 65C816 instruction addresses to one or more boolean bits <c>e</c>, <c>m</c>, and <c>x</c>.
///   A mode hint applies at its own address. <c>inferModes</c> enables W65C816 mode propagation along known paths.
///  </para>
///  <para>
///   An address with a bank's name before it, such as <c>"aux:$0400"</c>, which Retrocore Memory writes for marks
///   in a bank, is not the image's, so it is left out.
///  </para>
/// </remarks>
internal sealed class DisassemblyHints
{
    /// <summary>
    ///  Gets the places code starts, besides the program's first byte.
    /// </summary>
    internal List<uint> Entries { get; } = [];

    /// <summary>
    ///  Gets the ranges that are data: each one's first address and length.
    /// </summary>
    internal List<(uint Start, int Length)> Data { get; } = [];

    /// <summary>
    ///  Gets the names: labels inside the program, equates outside it.
    /// </summary>
    internal Dictionary<uint, string> Names { get; } = [];

    /// <summary>
    ///  Gets the comments, each above its address.
    /// </summary>
    internal Dictionary<uint, string> Comments { get; } = [];

    /// <summary>
    ///  Gets the subroutines that do not return, or take bytes after their JSR.
    /// </summary>
    internal Dictionary<uint, AnalysisCall> Calls { get; } = [];

    /// <summary>
    ///  Gets explicit mode bits for individual instruction addresses.
    /// </summary>
    internal Dictionary<uint, IsaDecodeState> Modes { get; } = [];

    /// <summary>
    ///  Gets whether to infer modes at other instruction boundaries.
    /// </summary>
    internal bool InferModes { get; private set; }

    /// <summary>
    ///  Gets whether the CPU's own vectors are entry points, such as the 6502's reset vector or the Z80's restarts;
    ///  <c>"vectors": false</c> turns them off for a program whose bytes there are something else.
    /// </summary>
    internal bool CpuVectors { get; private set; } = true;

    /// <summary>
    ///  Reads a hints file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The hints.</returns>
    /// <exception cref="InvalidDataException">The file is not hints.</exception>
    internal static DisassemblyHints Read(string path)
    {
        JsonObject root = JsonNode.Parse(File.ReadAllText(path)) as JsonObject
            ?? throw new InvalidDataException($"{path} is not a JSON object.");

        DisassemblyHints hints = new();
        foreach (JsonNode? entry in root["entries"] as JsonArray ?? [])
        {
            if (!Banked(entry)) { hints.Entries.Add(Address(entry)); }
        }

        foreach (JsonObject range in (root["data"] as JsonArray ?? []).OfType<JsonObject>())
        {
            if (Banked(range["start"])) { continue; }
            uint start = Address(range["start"]);
            int length = range["length"] is { } count ? count.GetValue<int>() : (int)(Address(range["end"]) - start + 1);
            if (length <= 0) { throw new InvalidDataException($"The data range at ${start:X4} is empty."); }
            hints.Data.Add((start, length));
        }

        foreach ((string key, JsonNode? value) in root["names"] as JsonObject ?? [])
        {
            if (!key.Contains(':', StringComparison.Ordinal)) { hints.Names[Address(key)] = Text(value); }
        }

        foreach ((string key, JsonNode? value) in root["comments"] as JsonObject ?? [])
        {
            if (!key.Contains(':', StringComparison.Ordinal)) { hints.Comments[Address(key)] = Text(value); }
        }

        foreach (JsonNode? entry in root["noReturn"] as JsonArray ?? [])
        {
            hints.Calls[Address(entry)] = AnalysisCall.NoReturn;
        }

        foreach ((string key, JsonNode? value) in root["inline"] as JsonObject ?? [])
        {
            bool zero = value is JsonValue text && text.TryGetValue(out string? word) && word == "zero";
            hints.Calls[Address(key)] = zero ? AnalysisCall.InlineZeroTerminated : AnalysisCall.InlineBytes(value?.GetValue<int>() ?? 0);
        }

        if (root["vectors"] is JsonValue vectors) { hints.CpuVectors = vectors.GetValue<bool>(); }

        if (root.TryGetPropertyValue("inferModes", out JsonNode? inference))
        {
            if (inference is not JsonValue flag || !flag.TryGetValue(out bool infer))
            {
                throw new InvalidDataException("The inferModes hint must be boolean.");
            }

            hints.InferModes = infer;
        }

        if (root.TryGetPropertyValue("modes", out JsonNode? modeHints))
        {
            JsonObject modes = modeHints as JsonObject
                ?? throw new InvalidDataException("The mode hints must be an object keyed by instruction address.");

            foreach ((string key, JsonNode? value) in modes)
            {
                if (key.Contains(':', StringComparison.Ordinal)) { continue; }
                uint address = Address(key);
                if (value is not JsonObject mode
                    || mode.Count == 0
                    || mode.Any(bit => bit.Key is not ("e" or "m" or "x") || bit.Value is not JsonValue flag || !flag.TryGetValue<bool>(out _)))
                {
                    throw new InvalidDataException($"The mode hint at ${address:X} must contain boolean e, m, or x bits.");
                }

                IsaDecodeState state = new(mode["e"]?.GetValue<bool>(), mode["m"]?.GetValue<bool>(), mode["x"]?.GetValue<bool>());
                if (!hints.Modes.TryAdd(address, state))
                {
                    throw new InvalidDataException($"More than one mode hint names address ${address:X}.");
                }
            }
        }

        return hints;
    }

    // Whether an address names a bank, as "aux:$0400" does.
    private static bool Banked(JsonNode? node) =>
        node is JsonValue value && value.TryGetValue(out string? text) && text.Contains(':', StringComparison.Ordinal);

    private static string Text(JsonNode? node) =>
        node?.GetValue<string>() ?? throw new InvalidDataException("A name or comment is empty.");

    // An address, of up to 24 bits; the program checks the hints' addresses against its CPU's width.
    private static uint Address(JsonNode? node)
    {
        if (node is JsonValue value && value.TryGetValue(out int number)) { return Checked(number); }
        return Address(node?.GetValue<string>() ?? throw new InvalidDataException("An address is missing."));
    }

    private static uint Address(string text) => Checked(CommandAddress.Parse(text));

    private static uint Checked(int address) => address is >= 0 and <= 0xFF_FFFF
        ? (uint)address
        : throw new OverflowException($"${address:X} is not an address of up to 24 bits.");
}
