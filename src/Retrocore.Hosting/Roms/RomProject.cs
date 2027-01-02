// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting.Project;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  An SDK folder: one whose <c>retrocore.json</c> has targets that build ROMs.
/// </summary>
/// <remarks>
///  <code>
///   {
///     "sdk": "1", "name": "my-iie-fixes", "cpu": "6502",
///     "targets": {
///       "firmware": {
///         "kind": "rom",
///         "title": "Enhanced IIe EF ROM with my fixes",
///         "fits": ["apple2-iie/ef"],
///         "sources": ["&lt;Roms/Apple2/AppleSoft/AppleSoft.asm&gt;", { "path": "&lt;Roms/Apple2/System/Monitor.asm&gt;", "address": "$F800" }]
///       }
///     }
///   }
///  </code>
/// </remarks>
/// <param name="Folder">The folder's full path.</param>
/// <param name="Name">Its name.</param>
/// <param name="Targets">The ROMs it builds.</param>
/// <param name="Problem">What is wrong with its <c>retrocore.json</c>, or null.</param>
internal sealed record RomProject(string Folder, string Name, IReadOnlyList<RomTarget> Targets, string? Problem)
{
    /// <summary>
    ///  The name of the file that makes a folder an SDK folder.
    /// </summary>
    internal const string FileName = "retrocore.json";

    /// <summary>
    ///  The <c>kind</c> of a target that builds a ROM.
    /// </summary>
    internal const string RomKind = "rom";

    /// <summary>
    ///  Gets how the file is read: with comments and commas at the ends of lists, and no name twice.
    /// </summary>
    internal static readonly JsonDocumentOptions Json = new()
    {
        AllowTrailingCommas = true,
        CommentHandling = JsonCommentHandling.Skip,
        AllowDuplicateProperties = false
    };

    // Each folder's, as long as its file's date stays the same.
    private static readonly ConcurrentDictionary<string, (DateTime Written, RomProject? Project)> s_read = new();

    /// <summary>
    ///  Reads a folder's <c>retrocore.json</c>.
    /// </summary>
    /// <param name="folder">The folder's full path.</param>
    /// <returns>The project, or null when it has no such file or the file builds no ROM.</returns>
    internal static RomProject? In(string folder)
    {
        string file = Path.Join(folder, FileName);
        if (!File.Exists(file)) { return null; }
        DateTime written = File.GetLastWriteTimeUtc(file);
        if (s_read.TryGetValue(folder, out (DateTime Written, RomProject? Project) kept) && kept.Written == written)
        {
            return kept.Project;
        }

        RomProject? project = Read(folder, file);
        s_read[folder] = (written, project);
        return project;
    }

    private static RomProject? Read(string folder, string file)
    {
        string name = Path.GetFileName(folder);
        try
        {
            JsonNode? json = JsonNode.Parse(File.ReadAllText(file), documentOptions: Json);
            name = json.String("name") ?? name;
            List<RomTarget> targets = [];
            foreach ((string target, JsonNode? node) in json.Object("targets") ?? [])
            {
                if (node.String("kind") == RomKind) { targets.Add(Target(folder, name, target, node, json)); }
            }

            return targets.Count == 0 ? null : new(folder, name, targets, Problem: null);
        }
        catch (Exception exception) when (exception is JsonException or InvalidOperationException || LaunchRoms.IsUnreadable(exception))
        {
            return new(folder, name, [], exception.Message);
        }
    }

    private static RomTarget Target(string folder, string project, string name, JsonNode? node, JsonNode? json)
    {
        string[] fits = [.. (node.Array("fits") ?? []).Select(fit => RomCatalog.BuiltIn.OnBoard((string?)fit ?? ""))];
        RomSocket socket = fits.Length != 0 && RomCatalog.BuiltIn.SocketOf(fits[0]) is { } known
            ? known
            : throw Wrong("'fits' must name a socket of the ROM library, such as \"apple2-iie/ef\"");

        string cpu = node.String("cpu") ?? json.String("cpu") ?? ProjectCpu.Mos6502.Name;
        RomSource[] sources = [.. (node.Array("sources") ?? []).Select(Source)];
        if (sources.Length == 0) { throw Wrong("it has no 'sources'"); }
        int size = node.Int("size") ?? socket.Size;
        if (size is <= 0 or > RomTarget.AddressSpace)
        {
            throw Wrong($"'size' must be from 1 to {RomTarget.AddressSpace}");
        }

        Dictionary<string, long> defines = Defines(json.Object("defines"), node.Object("defines"));
        int start = Address(node.String("address")) ?? socket.Address;
        if (socket.Upper is not null && start != socket.Address)
        {
            throw Wrong($"its 'address' isn't ${socket.Address:X4}, where the first half of '{socket.Id}' is");
        }

        RomChecksum[] checksums = node?["checksum"] switch
        {
            null => [],
            JsonArray given => [.. given.Select(Checksum)],
            _ => [WholeChecksum(node.String("checksum"))],
        };

        return new(
            folder,
            project,
            name,
            node.String("title") ?? name,
            node.String("description") is { Length: > 0 } description ? description : null,
            fits,
            CpuNamed(cpu),
            start,
            size,
            node.String("sha256")?.ToUpperInvariant(),
            node.String("version"),
            sources,
            defines,
            socket.Every,
            checksums,
            socket.Upper);

        // An address alone is for all of the ROM, or of an AT's two.
        RomChecksum WholeChecksum(string? address)
        {
            (int from, int length) = RomTarget.Image(start, size, socket.Every, socket.Upper);
            return Checked(new(Address(address) ?? throw Wrong("'checksum' must be an address, or a list"), from, length));
        }

        RomChecksum Checksum(JsonNode? sum) => Checked(new(
            Address(sum.String("address")) ?? throw Wrong("a 'checksum' has no 'address'"),
            Address(sum.String("from")) ?? throw Wrong("a 'checksum' has no 'from'"),
            sum.Int("size") is { } bytes and > 0 and <= RomTarget.AddressSpace
                ? bytes
                : throw Wrong($"a 'checksum' needs a 'size' from 1 to {RomTarget.AddressSpace}")));

        // A range is at most a ROM's size away from the chip, so that what is assembled stays small.
        RomChecksum Checked(RomChecksum sum)
        {
            (int from, int length) = RomTarget.Image(start, size, socket.Every, socket.Upper);
            bool isNear = sum.From + sum.Size > from - RomTarget.AddressSpace && sum.From < from + length + RomTarget.AddressSpace;
            return isNear && sum.Address >= sum.From && sum.Address < sum.From + sum.Size
                ? sum
                : throw Wrong($"its 'checksum', ${sum.Address:X4}, isn't one of its addresses");
        }

        RomSource Source(JsonNode? source)
        {
            string path = (source as JsonValue)?.GetValue<string>() ?? source.String("path") ?? throw Wrong("a source has no 'path'");
            AssemblyDialect? dialect = source.String("dialect") is { } given ? SourceBuild.Dialect(given) : null;
            int? size = source.Int("size");
            if (size is <= 0 or > RomTarget.AddressSpace)
            {
                throw Wrong($"a source's 'size' must be from 1 to {RomTarget.AddressSpace}");
            }

            ProjectCpu? cpu = source.String("cpu") is { } own ? CpuNamed(own) : null;
            return new(path, Address(source.String("address")), dialect, size, Defines(source.Object("defines")), cpu, Address(source.String("place")));
        }

        ProjectCpu CpuNamed(string named) =>
            (((ProjectCpu[])[ProjectCpu.I80286, ProjectCpu.Gpl]).FirstOrDefault(cpu => cpu.Name == named) ?? ProjectCpu.Named(named))
                ?? throw Wrong($"there is no CPU '{named}'");

        // Later ones come before earlier ones.
        Dictionary<string, long> Defines(params ReadOnlySpan<JsonObject?> given)
        {
            Dictionary<string, long> defines = [];
            foreach (JsonObject? each in given)
            {
                foreach ((string symbol, JsonNode? value) in each ?? [])
                {
                    // As a project's are: a number, true or false, or text such as "$C000".
                    string text = value?.GetValueKind() switch
                    {
                        JsonValueKind.True => "1",
                        JsonValueKind.False => "0",
                        _ => value?.ToString() ?? "",
                    };

                    defines[symbol] = DefineArgument.TryParse($"{symbol}={text}", out _, out long parsed)
                        ? parsed
                        : throw Wrong($"its define {symbol} = {text} isn't a symbol and a number");
                }
            }

            return defines;
        }

        int? Address(string? text)
        {
            if (text is null) { return null; }
            return text.StartsWith('$')
                && int.TryParse(text.AsSpan(1), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out int address)
                && address is >= 0 and <= 0xFF_FFFF
                    ? address
                    : throw Wrong($"'{text}' isn't an address such as \"$E000\"");
        }

        InvalidDataException Wrong(string problem) => new($"{FileName}: target {name}: {problem}.");
    }
}
