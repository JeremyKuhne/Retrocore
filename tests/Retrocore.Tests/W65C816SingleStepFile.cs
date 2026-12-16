// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Unicode;

namespace Retrocore.Tests;

/// <summary>
///  Loads and parses pinned W65C816 SingleStepTests fixtures.
/// </summary>
internal static class W65C816SingleStepFile
{
    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };
    private static readonly Lazy<(string Pin, IReadOnlyDictionary<string, (string Sha, int Size)> Files)> s_corpus =
        new(LoadCorpus);

    /// <summary>
    ///  Gets the SingleStepTests/65816 revision recorded in <c>W65C816Corpus.pin</c>.
    /// </summary>
    internal static string Pin => s_corpus.Value.Pin;

    /// <summary>
    ///  Reads and verifies one cached opcode fixture.
    /// </summary>
    /// <param name="opcode">The opcode as exactly two ASCII hexadecimal digits.</param>
    /// <param name="mode">The fixture mode: <c>e</c> for emulation or <c>n</c> for native.</param>
    /// <param name="cache">An isolated cache directory, or <see langword="null"/> for the external test cache.</param>
    /// <returns>The verified fixture file bytes.</returns>
    internal static byte[] ReadFixture(string opcode, char mode, string? cache = null) =>
        ReadFixture(opcode, mode, cache, trustedFiles: null);

    /// <summary>
    ///  Reads a synthetic fixture against explicit test-owned metadata instead of the upstream index.
    /// </summary>
    /// <param name="opcode">The opcode as exactly two ASCII hexadecimal digits.</param>
    /// <param name="mode">The fixture mode: <c>e</c> for emulation or <c>n</c> for native.</param>
    /// <param name="cache">An isolated cache directory, or <see langword="null"/> to test cache selection.</param>
    /// <param name="trustedFiles">The expected metadata for the synthetic files.</param>
    /// <returns>The verified fixture file bytes.</returns>
    internal static byte[] ReadSyntheticFixture(
        string opcode,
        char mode,
        string? cache,
        IReadOnlyDictionary<string, (string Sha, int Size)> trustedFiles)
    {
        return ReadFixture(opcode, mode, cache, trustedFiles);
    }

    private static byte[] ReadFixture(
        string opcode,
        char mode,
        string? cache,
        IReadOnlyDictionary<string, (string Sha, int Size)>? trustedFiles)
    {
        if (opcode.Length != 2 || !char.IsAsciiHexDigit(opcode[0]) || !char.IsAsciiHexDigit(opcode[1]))
        {
            throw new ArgumentException("Expected exactly two ASCII hexadecimal opcode digits.", nameof(opcode));
        }

        if (mode is not ('e' or 'n'))
        {
            throw new ArgumentOutOfRangeException(nameof(mode));
        }

        string file = $"{opcode.ToLowerInvariant()}.{mode}.json";
        string relativePath = $"v1/{file}";
        (string pin, IReadOnlyDictionary<string, (string Sha, int Size)> pinnedFiles) = s_corpus.Value;
        trustedFiles ??= pinnedFiles;
        string root = Path.GetFullPath(Path.Join(cache ?? GetCache(), pin));
        string fixtureDirectory = Path.Join(root, "v1");
        RequireCacheDirectories(fixtureDirectory);
        string manifestPath = Path.Join(root, "manifest.json");
        string fixturePath = Path.Join(fixtureDirectory, file);
        string? expectedHash = null;
        int expectedSize = 0;
        string supply = $"Supply SingleStepTests/65816 at {pin} as docs\\Development.md describes.";
        using (FileStream? index = TryOpenCacheFile(manifestPath))
        {
            if (index is null)
            {
                _ = CacheFileIsPresent(fixturePath);
                Assert.Inconclusive($"The W65C816 fixture manifest is missing ({manifestPath}). {supply}");
            }

            using JsonDocument manifest = ReadManifest(index);
            JsonElement manifestRoot = manifest.RootElement;
            if (manifestRoot.ValueKind != JsonValueKind.Object
                || !manifestRoot.TryGetProperty("pin", out JsonElement manifestPin)
                || manifestPin.ValueKind != JsonValueKind.String
                || manifestPin.GetString() != pin)
            {
                throw new InvalidDataException("Missing or mismatched W65C816 manifest pin.");
            }

            JsonElement files = Required(manifestRoot, "files");
            if (files.ValueKind != JsonValueKind.Array)
            {
                throw new InvalidDataException("The W65C816 manifest files property must be an array.");
            }

            HashSet<string> paths = [with(StringComparer.Ordinal)];
            foreach (JsonElement entry in files.EnumerateArray())
            {
                string path = RequiredString(entry, "path");
                string expectedSha = RequiredString(entry, "sha");
                if (!IsCanonicalManifestPath(path))
                {
                    throw new InvalidDataException($"Invalid W65C816 manifest path: {path}.");
                }

                if (!paths.Add(path))
                {
                    throw new InvalidDataException($"Duplicate W65C816 manifest entry: {path}.");
                }

                if (!IsGitSha(expectedSha))
                {
                    throw new InvalidDataException($"Invalid W65C816 manifest hash for {path}.");
                }

                if (!entry.TryGetProperty("size", out JsonElement size)
                    || size.ValueKind != JsonValueKind.Number
                    || !size.TryGetInt32(out int length)
                    || length < 0
                    || length > Array.MaxLength)
                {
                    throw new InvalidDataException($"Invalid W65C816 manifest size for {path}.");
                }

                if (!trustedFiles.TryGetValue(path, out (string Sha, int Size) trusted)
                    || trusted.Sha != expectedSha
                    || trusted.Size != length)
                {
                    throw new InvalidDataException($"W65C816 manifest metadata does not match the pinned tree for {path}.");
                }

                if (path == relativePath)
                {
                    expectedHash = trusted.Sha;
                    expectedSize = trusted.Size;
                }
            }
        }

        if (expectedHash is null)
        {
            _ = CacheFileIsPresent(fixturePath);
            Assert.Inconclusive($"Fixture {relativePath} is not listed in {manifestPath}. {supply}");
        }

        using FileStream? fixture = TryOpenCacheFile(fixturePath);
        if (fixture is null)
        {
            Assert.Inconclusive($"Fixture {relativePath} is absent from the external cache ({root}). {supply}");
        }

        long actualSize = fixture.Length;
        if (actualSize != expectedSize)
        {
            throw new InvalidDataException($"Pinned fixture size mismatch: {relativePath} (expected {expectedSize} bytes, found {actualSize}).");
        }

        byte[] bytes = new byte[expectedSize];
        fixture.ReadExactly(bytes);

        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA1);
        hash.AppendData(Encoding.UTF8.GetBytes($"blob {bytes.Length}\0"));
        hash.AppendData(bytes);
        string actualHash = Convert.ToHexString(hash.GetHashAndReset());
        return actualHash.Equals(expectedHash, StringComparison.OrdinalIgnoreCase)
            ? bytes
            : throw new InvalidDataException($"Pinned Git blob hash mismatch: {relativePath}.");
    }

    private static (string Pin, IReadOnlyDictionary<string, (string Sha, int Size)> Files) LoadCorpus()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        if (root is null)
        {
            throw new InvalidOperationException("The repository root was not found.");
        }

        string directory = Path.Join(root, "tests", "Retrocore.Tests");
        string pin = File.ReadAllText(Path.Join(directory, "W65C816Corpus.pin")).Trim();
        if (!IsGitSha(pin))
        {
            throw new InvalidDataException("Invalid W65C816 corpus pin.");
        }

        const int EntryCount = 256 * 2 + 1;
        string[] lines = File.ReadAllLines(Path.Join(directory, "W65C816Corpus.index"));
        if (lines.Length == 0 || lines[0] != $"pin {pin}")
        {
            throw new InvalidDataException("W65C816 trusted index pin does not match W65C816Corpus.pin.");
        }

        if (lines.Length != EntryCount + 2
            || !lines[1].StartsWith("tree ", StringComparison.Ordinal)
            || !IsGitSha(lines[1][5..]))
        {
            throw new InvalidDataException("Invalid W65C816 trusted index tree or entry count.");
        }

        Dictionary<string, (string Sha, int Size)> files = new(EntryCount, StringComparer.Ordinal);
        for (int i = 2; i < lines.Length; i++)
        {
            string[] row = lines[i].Split(' ');
            if (row.Length != 3
                || !IsCanonicalManifestPath(row[0])
                || !IsGitSha(row[1])
                || !int.TryParse(row[2], NumberStyles.None, CultureInfo.InvariantCulture, out int size)
                || size > Array.MaxLength
                || !files.TryAdd(row[0], (row[1], size)))
            {
                throw new InvalidDataException($"Invalid W65C816 trusted index row {i + 1}.");
            }
        }

        return (pin, files);
    }

    private static bool IsGitSha(string sha) =>
        sha.Length == 40 && sha.All(c => c is >= '0' and <= '9' or >= 'a' and <= 'f');

    private static JsonDocument ReadManifest(Stream stream)
    {
        using MemoryStream buffer = new();
        stream.CopyTo(buffer);
        ReadOnlyMemory<byte> bytes = buffer.GetBuffer().AsMemory(0, (int)buffer.Length);

        // The stream parser accepts a UTF-8 preamble; the byte parser does not.
        ReadOnlySpan<byte> preamble = Encoding.UTF8.Preamble;
        return ParseJson(bytes.Span.StartsWith(preamble) ? bytes[preamble.Length..] : bytes);
    }

    private static JsonDocument ParseJson(ReadOnlyMemory<byte> bytes)
    {
        ReadOnlySpan<byte> utf8 = bytes.Span;
        if (!Utf8.IsValid(utf8))
        {
            throw new JsonException("W65C816 JSON must be valid UTF-8.");
        }

        // JsonDocument decodes text lazily. Only Unicode escapes can hide lone surrogates in valid UTF-8.
        if (utf8.IndexOf("\\u"u8) >= 0)
        {
            ValidateEscapedText(utf8);
        }

        return JsonDocument.Parse(bytes, s_strict);
    }

    private static void ValidateEscapedText(ReadOnlySpan<byte> utf8)
    {
        Utf8JsonReader reader = new(utf8);
        while (reader.Read())
        {
            if (reader.ValueIsEscaped && reader.TokenType is JsonTokenType.String or JsonTokenType.PropertyName)
            {
                try
                {
                    _ = reader.GetString();
                }
                catch (InvalidOperationException exception)
                {
                    throw new JsonException("W65C816 JSON strings and property names must be well-formed Unicode.", exception);
                }
            }
        }
    }

    private static string GetCache()
    {
        string? cache = Environment.GetEnvironmentVariable("RETROCORE_TEST_CACHE");
        if (string.IsNullOrEmpty(cache))
        {
            return ExternalTestData.DefaultCache;
        }

        return Path.IsPathFullyQualified(cache)
            ? cache
            : throw new InvalidOperationException("RETROCORE_TEST_CACHE must be an absolute path.");
    }

    private static bool IsCanonicalManifestPath(string path)
    {
        if (path == "LICENCE")
        {
            return true;
        }

        return path.Length == 12
            && path.StartsWith("v1/", StringComparison.Ordinal)
            && path[3] is (>= '0' and <= '9') or (>= 'a' and <= 'f')
            && path[4] is (>= '0' and <= '9') or (>= 'a' and <= 'f')
            && path[5] == '.'
            && path[6] is 'e' or 'n'
            && path.EndsWith(".json", StringComparison.Ordinal);
    }

    private static void RequireCacheDirectories(string path)
    {
        Stack<string> directories = new();
        for (string directory = path; Path.GetDirectoryName(directory) is { } parent; directory = parent)
        {
            directories.Push(directory);
        }

        foreach (string directory in directories)
        {
            if (GetCacheEntryAttributes(directory) is not { } attributes)
            {
                return;
            }

            // A dangling junction can still have the directory attribute.
            if ((attributes & FileAttributes.Directory) == 0
                || ((attributes & FileAttributes.ReparsePoint) != 0
                    && Directory.ResolveLinkTarget(directory, returnFinalTarget: true) is { } target
                    && !Directory.Exists(target.FullName)))
            {
                throw new InvalidDataException($"W65C816 cache component is not a directory: {directory}.");
            }
        }
    }

    private static bool CacheFileIsPresent(string path)
    {
        if (GetCacheEntryAttributes(path) is not { } attributes)
        {
            return false;
        }

        if ((attributes & FileAttributes.Directory) != 0
            || (OperatingSystem.IsLinux() || OperatingSystem.IsMacOS()
                ? !IsRegularUnixCacheFile(path)
                : (attributes & FileAttributes.ReparsePoint) != 0
                    && File.ResolveLinkTarget(path, returnFinalTarget: true) is { } target
                    && !File.Exists(target.FullName)))
        {
            throw new InvalidDataException($"W65C816 cache entry is not a regular file: {path}.");
        }

        return true;
    }

    private static FileStream? TryOpenCacheFile(string path)
    {
        try
        {
            return CacheFileIsPresent(path)
                ? File.Open(path, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete)
                : null;
        }
        catch (IOException exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            // A link may have become dangling between the type check and the open.
            if (GetCacheEntryAttributes(path) is not null)
            {
                throw new InvalidDataException($"W65C816 cache entry is not a regular file: {path}.", exception);
            }

            return null;
        }
    }

    private static FileAttributes? GetCacheEntryAttributes(string path)
    {
        try
        {
            return File.GetAttributes(path);
        }
        catch (IOException exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            return null;
        }
    }

    private static bool IsRegularUnixCacheFile(string path)
    {
        ProcessStartInfo start = new("/bin/sh")
        {
            UseShellExecute = false,
            ArgumentList = { "-c", "test -f \"$1\"", "w65c816-cache-file", path }
        };

        using Process process = Process.Start(start) ?? throw new InvalidOperationException("Could not check the W65C816 cache file type.");
        process.WaitForExit();
        return process.ExitCode switch
        {
            0 => true,
            1 => false,
            _ => throw new IOException($"Unable to check W65C816 cache file type (test exit {process.ExitCode}): {path}.")
        };
    }

    /// <summary>
    ///  Parses every test in a fixture file.
    /// </summary>
    /// <param name="bytes">The UTF-8 JSON bytes.</param>
    /// <returns>The parsed tests.</returns>
    internal static List<W65C816SingleStepTest> Read(ReadOnlyMemory<byte> bytes)
    {
        using JsonDocument document = ParseJson(bytes);
        JsonElement root = document.RootElement;
        if (root.ValueKind != JsonValueKind.Array)
        {
            throw new InvalidDataException("A 65816 fixture file must contain an array of tests.");
        }

        List<W65C816SingleStepTest> tests = [with(capacity: root.GetArrayLength())];
        foreach (JsonElement element in root.EnumerateArray())
        {
            tests.Add(new(
                RequiredString(element, "name"),
                ReadState(Required(element, "initial")),
                ReadState(Required(element, "final")),
                ReadCycles(Required(element, "cycles"))));
        }

        return tests;
    }

    private static W65C816SingleStepState ReadState(JsonElement state) => new(
        RequiredUInt16(state, "pc"),
        RequiredUInt16(state, "s"),
        RequiredByte(state, "p"),
        RequiredUInt16(state, "a"),
        RequiredUInt16(state, "x"),
        RequiredUInt16(state, "y"),
        RequiredByte(state, "dbr"),
        RequiredUInt16(state, "d"),
        RequiredByte(state, "pbr"),
        RequiredBoolean(state, "e"),
        ReadMemory(Required(state, "ram")));

    private static List<(uint Address, byte Value)> ReadMemory(JsonElement memory)
    {
        if (memory.ValueKind != JsonValueKind.Array)
        {
            throw new InvalidDataException("The state RAM must be an array.");
        }

        List<(uint Address, byte Value)> bytes = [with(capacity: memory.GetArrayLength())];
        foreach (JsonElement entry in memory.EnumerateArray())
        {
            if (entry.ValueKind != JsonValueKind.Array || entry.GetArrayLength() != 2)
            {
                throw new InvalidDataException("A RAM entry must contain an address and byte value.");
            }

            bytes.Add((RequiredAddress(entry[0]), RequiredByte(entry[1])));
        }

        return bytes;
    }

    private static List<W65C816Cycle> ReadCycles(JsonElement cycles)
    {
        if (cycles.ValueKind != JsonValueKind.Array)
        {
            throw new InvalidDataException("The cycle trace must be an array.");
        }

        List<W65C816Cycle> result = [with(capacity: cycles.GetArrayLength())];
        foreach (JsonElement cycle in cycles.EnumerateArray())
        {
            if (cycle.ValueKind != JsonValueKind.Array || cycle.GetArrayLength() != 3)
            {
                throw new InvalidDataException("A cycle must contain an address, value and output string.");
            }

            uint? address = NullableAddress(cycle[0]);
            byte? value = NullableByte(cycle[1]);
            string outputs = RequiredString(cycle[2]);
            (W65C816BusPins pins, W65C816Rwb rwb) = ReadOutputs(outputs, address, value);
            W65C816Cycle parsed = new(address, value, pins, rwb);
            if (parsed.IsAddressValid && (address is null || value is null))
            {
                throw new InvalidDataException("A VDA/VPA-qualified cycle must include both an address and a data value.");
            }

            result.Add(parsed);
        }

        return result;
    }

    private static (W65C816BusPins Pins, W65C816Rwb Rwb) ReadOutputs(string outputs, uint? address, byte? value)
    {
        if (outputs.Length != 8)
        {
            throw new InvalidDataException($"A cycle output string must have 8 characters, not {outputs.Length}.");
        }

        W65C816BusPins pins = 0;
        AddPin(outputs, 0, 'd', W65C816BusPins.Vda, ref pins);
        AddPin(outputs, 1, 'p', W65C816BusPins.Vpa, ref pins);
        AddPin(outputs, 2, 'v', W65C816BusPins.Vpb, ref pins);
        AddPin(outputs, 4, 'e', W65C816BusPins.Emulation, ref pins);
        AddPin(outputs, 5, 'm', W65C816BusPins.Accumulator8, ref pins);
        AddPin(outputs, 6, 'x', W65C816BusPins.Index8, ref pins);
        AddPin(outputs, 7, 'l', W65C816BusPins.MemoryLock, ref pins);
        W65C816Rwb rwb = outputs[3] switch
        {
            'r' => W65C816Rwb.Read,
            'w' => W65C816Rwb.Write,
            '-' when outputs == "--------" && address is null && value is null => W65C816Rwb.NotDriven,
            _ => throw new InvalidDataException($"Invalid RWB output '{outputs[3]}'.")
        };

        return (pins, rwb);
    }

    private static void AddPin(string outputs, int index, char active, W65C816BusPins pin, ref W65C816BusPins pins)
    {
        if (outputs[index] == active)
        {
            pins |= pin;
        }
        else if (outputs[index] != '-')
        {
            throw new InvalidDataException($"Invalid cycle output '{outputs[index]}' at position {index}.");
        }
    }

    private static JsonElement Required(JsonElement element, string name)
    {
        if (!element.TryGetProperty(name, out JsonElement value))
        {
            throw new InvalidDataException($"Required fixture property '{name}' is missing.");
        }

        return value;
    }

    private static string RequiredString(JsonElement element, string name) =>
        RequiredString(Required(element, name));

    private static string RequiredString(JsonElement element)
    {
        string? value = element.ValueKind == JsonValueKind.String ? element.GetString() : null;
        return value ?? throw new InvalidDataException("Expected a fixture string.");
    }

    private static ushort RequiredUInt16(JsonElement element, string name) =>
        RequiredUInt16(Required(element, name));

    private static ushort RequiredUInt16(JsonElement element) =>
        element.TryGetUInt16(out ushort value)
            ? value
            : throw new InvalidDataException("Expected a 16-bit fixture value.");

    private static uint RequiredUInt32(JsonElement element) =>
        element.TryGetUInt32(out uint value)
            ? value
            : throw new InvalidDataException("Expected a 32-bit fixture address.");

    private static uint RequiredAddress(JsonElement element)
    {
        uint address = RequiredUInt32(element);
        return address <= 0xFF_FFFF
            ? address
            : throw new InvalidDataException($"Fixture address exceeds 24 bits: ${address:X8}.");
    }

    private static byte RequiredByte(JsonElement element, string name) =>
        RequiredByte(Required(element, name));

    private static byte RequiredByte(JsonElement element) =>
        element.TryGetByte(out byte value)
            ? value
            : throw new InvalidDataException("Expected an 8-bit fixture value.");

    private static bool RequiredBoolean(JsonElement element, string name)
    {
        JsonElement value = Required(element, name);
        return value.TryGetByte(out byte result) && result <= 1
            ? result == 1
            : throw new InvalidDataException($"Expected fixture property '{name}' to be 0 or 1.");
    }

    private static uint? NullableAddress(JsonElement element) =>
        element.ValueKind == JsonValueKind.Null ? null : RequiredAddress(element);

    private static byte? NullableByte(JsonElement element) =>
        element.ValueKind == JsonValueKind.Null ? null : RequiredByte(element);
}
