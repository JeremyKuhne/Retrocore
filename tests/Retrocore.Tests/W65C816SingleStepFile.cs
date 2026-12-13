// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Retrocore.Tests;

/// <summary>
///  Loads and parses pinned W65C816 SingleStepTests fixtures.
/// </summary>
internal static class W65C816SingleStepFile
{
    /// <summary>
    ///  Gets the upstream fixture revision shared with the fetcher.
    /// </summary>
    internal static string Pin
    {
        get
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

            string pin = File.ReadAllText(Path.Join(root, "tests", "Retrocore.Tests", "W65C816Corpus.pin")).Trim();
            return pin.Length == 40 && pin.All(c => c is >= '0' and <= '9' or >= 'a' and <= 'f')
                ? pin
                : throw new InvalidDataException("Invalid W65C816 corpus pin.");
        }
    }

    /// <summary>
    ///  Reads and verifies one cached opcode fixture.
    /// </summary>
    /// <param name="opcode">The opcode as two hexadecimal digits.</param>
    /// <param name="mode">The fixture mode: <c>e</c> for emulation or <c>n</c> for native.</param>
    /// <param name="cache">An isolated cache directory, or <see langword="null"/> for the external test cache.</param>
    /// <returns>The verified fixture file bytes.</returns>
    internal static byte[] ReadFixture(string opcode, char mode, string? cache = null)
    {
        if (opcode.Length != 2 || !byte.TryParse(opcode, System.Globalization.NumberStyles.HexNumber, provider: null, out _))
        {
            throw new ArgumentException("Expected a two-digit hexadecimal opcode.", nameof(opcode));
        }

        if (mode is not ('e' or 'n'))
        {
            throw new ArgumentOutOfRangeException(nameof(mode));
        }

        string relativePath = $"v1/{opcode.ToLowerInvariant()}.{mode}.json";
        string pin = Pin;
        string root = Path.Join(cache ?? ExternalTestData.Cache, pin);
        string manifestPath = Path.Join(root, "manifest.json");
        byte[] manifestBytes;
        try
        {
            manifestBytes = File.ReadAllBytes(manifestPath);
        }
        catch (FileNotFoundException)
        {
            Assert.Inconclusive($"External 65816 fixtures are missing ({manifestPath}). Run tools\\Fetch-W65C816Tests.ps1 with PowerShell 7.");
            throw;
        }
        catch (DirectoryNotFoundException)
        {
            Assert.Inconclusive($"External 65816 fixtures are missing ({manifestPath}). Run tools\\Fetch-W65C816Tests.ps1 with PowerShell 7.");
            throw;
        }

        string? expectedHash = null;
        using (JsonDocument manifest = JsonDocument.Parse(manifestBytes))
        {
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
                if (!paths.Add(path))
                {
                    throw new InvalidDataException($"Duplicate W65C816 manifest entry: {path}.");
                }

                if (expectedSha.Length != 40 || expectedSha.Any(c => c is not (>= '0' and <= '9' or >= 'a' and <= 'f')))
                {
                    throw new InvalidDataException($"Invalid W65C816 manifest hash for {path}.");
                }

                if (path == relativePath)
                {
                    expectedHash = expectedSha;
                }
            }
        }

        if (expectedHash is null)
        {
            Assert.Inconclusive($"Fixture {relativePath} was not fetched. Run tools\\Fetch-W65C816Tests.ps1 -Opcode {opcode} -Mode {(mode == 'e' ? "emulation" : "native")}.");
        }

        string fixturePath = Path.Join(root, relativePath.Replace('/', Path.DirectorySeparatorChar));
        byte[] bytes;
        try
        {
            bytes = File.ReadAllBytes(fixturePath);
        }
        catch (FileNotFoundException)
        {
            Assert.Inconclusive($"Fixture {relativePath} is absent from the external cache. Run tools\\Fetch-W65C816Tests.ps1 -Opcode {opcode} -Mode {(mode == 'e' ? "emulation" : "native")}.");
            throw;
        }
        catch (DirectoryNotFoundException)
        {
            Assert.Inconclusive($"Fixture {relativePath} is absent from the external cache. Run tools\\Fetch-W65C816Tests.ps1 -Opcode {opcode} -Mode {(mode == 'e' ? "emulation" : "native")}.");
            throw;
        }

        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA1);
        hash.AppendData(Encoding.UTF8.GetBytes($"blob {bytes.Length}\0"));
        hash.AppendData(bytes);
        string actualHash = Convert.ToHexString(hash.GetHashAndReset());
        return actualHash.Equals(expectedHash, StringComparison.OrdinalIgnoreCase)
            ? bytes
            : throw new InvalidDataException($"Pinned Git blob hash mismatch: {relativePath}.");
    }

    /// <summary>
    ///  Parses every test in a fixture file.
    /// </summary>
    /// <param name="bytes">The UTF-8 JSON bytes.</param>
    /// <returns>The parsed tests.</returns>
    internal static List<W65C816SingleStepTest> Read(ReadOnlyMemory<byte> bytes)
    {
        using JsonDocument document = JsonDocument.Parse(bytes);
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
            (W65C816BusPins pins, W65C816Rwb rwb) = ReadOutputs(outputs);
            result.Add(new(address, value, pins, rwb));
        }

        return result;
    }

    private static (W65C816BusPins Pins, W65C816Rwb Rwb) ReadOutputs(string outputs)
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
            '-' => W65C816Rwb.NotDriven,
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
