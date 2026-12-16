// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Text;
using System.Text.Json;

namespace Retrocore.Tests;

/// <summary>
///  Tests the W65C816 fixture loader and trace format.
/// </summary>
[TestClass]
public sealed class W65C816SingleStepFileTests
{
    private const string EmptyBlobHash = "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391";
    private const string LfBlobHash = "fe51488c7066f6687ef680d6bfaa4f7768ef205c";

    /// <summary>
    ///  Preserves state and distinguishes qualified accesses from inactive or unqualified cycles.
    /// </summary>
    [TestMethod]
    public void ReadsFixtureStateAndQualifiedAndUnqualifiedCycles()
    {
        const string fixture =
            """[{"name":"sample","initial":{"pc":4660,"s":511,"p":171,"a":4660,"x":2,"y":3,"dbr":4,"d":5,"pbr":6,"e":1,"ram":[[1193046,90]]},"final":{"pc":4661,"s":511,"p":43,"a":4660,"x":2,"y":3,"dbr":4,"d":5,"pbr":6,"e":1,"ram":[]},"cycles":[[1193046,90,"d--remx-"],[1193046,90,"---wemxl"],[null,null,"---w----"],[65534,18,"d-vremx-"],[65534,18,"--vremx-"]]}]""";

        W65C816SingleStepTest test = W65C816SingleStepFile.Read(Encoding.UTF8.GetBytes(fixture))[0];

        test.Name.Should().Be("sample");
        test.Initial.ProgramCounter.Should().Be(0x1234);
        test.Initial.StackPointer.Should().Be(0x01FF);
        test.Initial.Accumulator.Should().Be(0x1234);
        test.Initial.Memory.Should().ContainSingle();
        test.Initial.Memory[0].Address.Should().Be(0x123456);
        test.Initial.Memory[0].Value.Should().Be(0x5A);
        test.Cycles[0].IsMemoryRead.Should().BeTrue();
        test.Cycles[1].IsAddressValid.Should().BeFalse();
        test.Cycles[1].IsMemoryWrite.Should().BeFalse();
        test.Cycles[1].Rwb.Should().Be(W65C816Rwb.Write);
        test.Cycles[2].Rwb.Should().Be(W65C816Rwb.Write);
        test.Cycles[2].Address.Should().BeNull();
        test.Cycles[2].Value.Should().BeNull();
        test.Cycles[3].IsAddressValid.Should().BeTrue();
        test.Cycles[3].IsMemoryRead.Should().BeTrue();
        test.Cycles[3].Pins.Should().HaveFlag(W65C816BusPins.Vpb);
        test.Cycles[4].IsAddressValid.Should().BeFalse();
        test.Cycles[4].IsMemoryRead.Should().BeFalse();
        test.Cycles[4].IsMemoryWrite.Should().BeFalse();
        test.Cycles[4].Pins.Should().HaveFlag(W65C816BusPins.Vpb);
    }

    /// <summary>
    ///  A later PC cannot conceal an out-of-range value in the same fixture state.
    /// </summary>
    [TestMethod]
    public void RejectsDuplicateFixtureProperty()
    {
        const string fixture = """
            [{"name":"sample",
              "initial":{"pc":65536,"pc":65535,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]},
              "final":{"pc":0,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]},
              "cycles":[]}]
            """;

        Action read = () => W65C816SingleStepFile.Read(Encoding.UTF8.GetBytes(fixture));

        read.Should().Throw<JsonException>();
    }

    /// <summary>
    ///  Invalid UTF-8 is rejected even in a fixture field the reader does not use.
    /// </summary>
    [TestMethod]
    public void RejectsMalformedUtf8InFixture()
    {
        byte[] fixture = """
            [{"name":"sample","ignored":"@",
              "initial":{"pc":0,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]},
              "final":{"pc":0,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]},
              "cycles":[]}]
            """u8.ToArray();

        fixture[Array.IndexOf(fixture, (byte)'@')] = 0xff;
        Action read = () => W65C816SingleStepFile.Read(fixture);
        read.Should().Throw<JsonException>();
    }

    /// <summary>
    ///  Fixture strings and property names must be well-formed even in ignored metadata.
    /// </summary>
    /// <param name="metadata">The ignored JSON object containing escaped text.</param>
    /// <param name="valid">Whether all of its escapes form valid Unicode.</param>
    [TestMethod]
    [DataRow("""{"unused":"\uD800"}""", false)]
    [DataRow("""{"unused":"\uDC00"}""", false)]
    [DataRow("""{"\uD800":null}""", false)]
    [DataRow("""{"\uD83D\uDC00":"\uD83D\uDC00"}""", true)]
    public void ChecksFixtureEscapedUnicode(string metadata, bool valid)
    {
        const string state = """{"pc":0,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]}""";
        byte[] fixture = Encoding.UTF8.GetBytes(
            $$"""[{"name":"\uD83D\uDC00","metadata":{{metadata}},"initial":{{state}},"final":{{state}},"cycles":[]}]""");

        if (valid)
        {
            W65C816SingleStepFile.Read(fixture).Should().ContainSingle().Which.Name.Should().Be("\U0001F400");
        }
        else
        {
            Action read = () => W65C816SingleStepFile.Read(fixture);
            read.Should().Throw<JsonException>();
        }
    }

    /// <summary>
    ///  Rejects output strings that do not use the documented fixture pin and RWB alphabets.
    /// </summary>
    /// <param name="outputs">The invalid cycle output string.</param>
    [TestMethod]
    [DataRow("d--q----")]
    [DataRow("d---e---")]
    public void RejectsMalformedCycleOutput(string outputs)
    {
        Action read = () => ReadCycleFixture($$"""[0,0,"{{outputs}}"]""");

        read.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A data or program address qualifier requires both an address and data in the fixture.
    /// </summary>
    /// <param name="cycle">The cycle with a missing address or data.</param>
    [TestMethod]
    [DataRow("""[null,null,"d--r----"]""")]
    [DataRow("""[null,18,"-p-r----"]""")]
    [DataRow("""[4660,null,"d--w----"]""")]
    public void RejectsQualifiedCycleMissingAddressOrData(string cycle)
    {
        Action read = () => ReadCycleFixture(cycle);

        read.Should().Throw<InvalidDataException>()
            .WithMessage("A VDA/VPA-qualified cycle must include both an address and a data value.");
    }

    /// <summary>
    ///  Accepts an undriven cycle only when no bus output, address or value is present.
    /// </summary>
    /// <param name="address">The cycle address, when any.</param>
    /// <param name="value">The cycle value, when any.</param>
    /// <param name="outputs">The eight output pins.</param>
    /// <param name="accepted">Whether the cycle is valid.</param>
    [TestMethod]
    [DataRow(null, null, "--------", true)]
    [DataRow(0, null, "--------", false)]
    [DataRow(null, 0, "--------", false)]
    [DataRow(null, null, "---v----", false)]
    public void ReadsOnlyWhollyUndrivenCycles(
        int? address,
        int? value,
        string outputs,
        bool accepted)
    {
        string addressText = address?.ToString(System.Globalization.CultureInfo.InvariantCulture) ?? "null";
        string valueText = value?.ToString(System.Globalization.CultureInfo.InvariantCulture) ?? "null";
        string cycle = $$"""[{{addressText}},{{valueText}},"{{outputs}}"]""";

        if (accepted)
        {
            W65C816Cycle parsed = ReadCycleFixture(cycle);
            parsed.Rwb.Should().Be(W65C816Rwb.NotDriven);
            parsed.IsAddressValid.Should().BeFalse();
            parsed.Address.Should().BeNull();
            parsed.Value.Should().BeNull();
        }
        else
        {
            Action read = () => ReadCycleFixture(cycle);
            read.Should().Throw<InvalidDataException>();
        }
    }

    /// <summary>
    ///  Checks parsed state and cycle invariants against representative software-model fixtures, not a CPU.
    /// </summary>
    /// <param name="opcode">The fixture opcode.</param>
    /// <param name="mode">The fixture processor mode.</param>
    [TestMethod]
    [DataRow("00", 'e')]
    [DataRow("00", 'n')]
    [DataRow("20", 'e')]
    [DataRow("20", 'n')]
    [DataRow("40", 'e')]
    [DataRow("40", 'n')]
    [DataRow("ee", 'e')]
    [DataRow("ee", 'n')]
    [DataRow("ea", 'e')]
    [DataRow("ea", 'n')]
    public void ReadsPinnedOpcodeFixture(string opcode, char mode)
    {
        byte[] bytes = W65C816SingleStepFile.ReadFixture(opcode, mode);
        List<W65C816SingleStepTest> tests = W65C816SingleStepFile.Read(bytes);

        tests.Should().NotBeEmpty();
        tests.Should().OnlyContain(test => test.Initial.Emulation == (mode == 'e'));
        tests.Should().OnlyContain(test => test.Cycles.Count > 0);
        foreach (W65C816SingleStepTest test in tests)
        {
            foreach (W65C816Cycle cycle in test.Cycles)
            {
                if (cycle.Value is null || cycle.Address is null)
                {
                    cycle.IsAddressValid.Should().BeFalse(test.Name);
                }

                if ((cycle.Pins & W65C816BusPins.Vpb) != 0)
                {
                    cycle.IsAddressValid.Should().BeTrue(test.Name);
                    cycle.IsMemoryRead.Should().BeTrue(test.Name);
                    cycle.Address.Should().NotBeNull(test.Name);
                    cycle.Value.Should().NotBeNull(test.Name);
                }
            }

            if (opcode == "00")
            {
                test.Cycles.Count(cycle => (cycle.Pins & W65C816BusPins.Vpb) != 0).Should().Be(2, test.Name);
            }
            else
            {
                test.Cycles.Should().NotContain(cycle => (cycle.Pins & W65C816BusPins.Vpb) != 0);
            }

            W65C816Cycle[] unqualifiedWrites = [.. test.Cycles.Where(cycle => !cycle.IsAddressValid && cycle.Rwb == W65C816Rwb.Write)];
            if (opcode == "ee" && mode == 'e')
            {
                unqualifiedWrites.Should().ContainSingle(test.Name);
                unqualifiedWrites[0].IsMemoryWrite.Should().BeFalse(test.Name);
            }
            else
            {
                unqualifiedWrites.Should().BeEmpty(test.Name);
            }

            bool hasNullData = opcode is "20" or "40" or "ea" || (opcode == "ee" && mode == 'n');
            test.Cycles.Any(cycle => cycle.Value is null).Should().Be(hasNullData, test.Name);
        }
    }

    /// <summary>
    ///  Rejects missing or mismatched manifest provenance before looking for a fixture.
    /// </summary>
    /// <param name="manifest">The invalid manifest JSON.</param>
    [TestMethod]
    [DataRow("""{"files":[]}""")]
    [DataRow("""{"pin":null,"files":[]}""")]
    [DataRow("""{"pin":"wrong-revision","files":[]}""")]
    [DataRow("""[]""")]
    public void RejectsUnpinnedManifest(string manifest)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = Path.Join(cache.FullName, W65C816SingleStepFile.Pin);
            Directory.CreateDirectory(root);
            File.WriteAllText(Path.Join(root, "manifest.json"), manifest);
            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);

            read.Should().Throw<InvalidDataException>().WithMessage("*manifest pin*");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  An absolute processor cache override takes precedence; empty or unset uses the default.
    /// </summary>
    /// <param name="overrideName">The override directory to make absolute, or the empty or unset value.</param>
    /// <param name="selectedName">The directory that must supply the fixture.</param>
    [TestMethod]
    [DoNotParallelize]
    [DataRow(null, "processor-tests")]
    [DataRow("", "processor-tests")]
    [DataRow("override", "override")]
    public void ReadsFromAbsoluteOverrideOrDefault(string? overrideName, string selectedName)
    {
        const string fixtureVariable = "RETROCORE_TEST_CACHE";
        const string cacheVariable = "RETROCORE_CACHE";
        string? fixtureOverride = Environment.GetEnvironmentVariable(fixtureVariable);
        string? cacheOverride = Environment.GetEnvironmentVariable(cacheVariable);
        DirectoryInfo root = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            Environment.SetEnvironmentVariable(
                fixtureVariable,
                string.IsNullOrEmpty(overrideName) ? overrideName : Path.Join(root.FullName, overrideName));

            Environment.SetEnvironmentVariable(cacheVariable, root.FullName);
            string cache = Path.Join(root.FullName, selectedName);
            WriteCache(cache);

            Func<byte[]> read = () => ReadSyntheticFixture("ea", 'e');
            read.Should().NotThrow().Which.Should().BeEmpty();
        }
        finally
        {
            Environment.SetEnvironmentVariable(fixtureVariable, fixtureOverride);
            Environment.SetEnvironmentVariable(cacheVariable, cacheOverride);
            root.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A relative override is a configuration error, not a missing external fixture.
    /// </summary>
    /// <param name="relative">The relative cache override.</param>
    [TestMethod]
    [DoNotParallelize]
    [DataRow("fixture-cache")]
    [DataRow("C:fixture-cache")]
    public void RejectsRelativeCacheOverrideBeforeLookingForFixtures(string relative)
    {
        const string variable = "RETROCORE_TEST_CACHE";
        string? before = Environment.GetEnvironmentVariable(variable);
        try
        {
            Environment.SetEnvironmentVariable(variable, relative);
            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e');

            read.Should().Throw<InvalidOperationException>().WithMessage("RETROCORE_TEST_CACHE must be an absolute path.");
        }
        finally
        {
            Environment.SetEnvironmentVariable(variable, before);
        }
    }

    /// <summary>
    ///  The shared reader still honors the empty and relative overrides used by legacy fixture suites.
    /// </summary>
    /// <param name="cacheOverride">The override relative to the test process directory.</param>
    [TestMethod]
    [DoNotParallelize]
    [DataRow("")]
    [DataRow("fixture-cache")]
    public void LegacyReaderKeepsItsCacheOverrideSemantics(string cacheOverride)
    {
        const string variable = "RETROCORE_TEST_CACHE";
        const string defaultVariable = "RETROCORE_CACHE";
        const string fixture = "fixture.json";
        string? before = Environment.GetEnvironmentVariable(variable);
        string? defaultBefore = Environment.GetEnvironmentVariable(defaultVariable);
        string directory = Environment.CurrentDirectory;
        DirectoryInfo temp = Directory.CreateTempSubdirectory("retrocore-legacy-fixtures-");
        try
        {
            Environment.CurrentDirectory = temp.FullName;
            Environment.SetEnvironmentVariable(variable, cacheOverride);
            Environment.SetEnvironmentVariable(defaultVariable, temp.FullName);
            string pinned = Path.Join(temp.FullName, cacheOverride, ExternalTestData.SingleStepPin);
            Directory.CreateDirectory(pinned);
            File.WriteAllBytes(Path.Join(pinned, fixture), []);
            File.WriteAllText(Path.Join(pinned, "manifest.json"),
                """[{"path":"fixture.json","sha":"e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"}]""");

            Func<byte[]> read = () => ExternalTestData.Read(ExternalTestData.SingleStepPin, fixture);
            read.Should().NotThrow().Which.Should().BeEmpty();
        }
        finally
        {
            Environment.CurrentDirectory = directory;
            Environment.SetEnvironmentVariable(variable, before);
            Environment.SetEnvironmentVariable(defaultVariable, defaultBefore);
            temp.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Missing external data is Inconclusive, whether the manifest, entry or file is absent.
    /// </summary>
    /// <param name="missing">The missing cache component.</param>
    [TestMethod]
    [DataRow("manifest")]
    [DataRow("entry")]
    [DataRow("other-entries")]
    [DataRow("unlisted-file")]
    [DataRow("v1")]
    [DataRow("fixture")]
    public void MissingFixtureIsInconclusive(string missing)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            string path = Path.Join(root, "v1", "ea.e.json");
            switch (missing)
            {
                case "manifest":
                    File.Delete(Path.Join(root, "manifest.json"));
                    break;
                case "entry":
                    File.WriteAllText(Path.Join(root, "manifest.json"), JsonSerializer.Serialize(new
                    {
                        pin = W65C816SingleStepFile.Pin,
                        files = Array.Empty<object>()
                    }));

                    break;
                case "other-entries":
                    WritePartialManifest(root);
                    Directory.CreateDirectory(Path.Join(root, "v1", "ea.n.json"));
                    break;
                case "unlisted-file":
                    WritePartialManifest(root);
                    File.Delete(path);
                    break;
                case "fixture":
                    File.Delete(path);
                    break;
                case "v1":
                    Directory.Delete(Path.Join(root, "v1"), recursive: true);
                    break;
            }

            // On Windows this proves the reader can skip the unindexed fixture without opening it.
            using FileStream? locked = OperatingSystem.IsWindows() && missing is "manifest" or "entry" or "other-entries"
                ? File.Open(path, FileMode.Open, FileAccess.Read, FileShare.None)
                : null;

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);

            read.Should().Throw<AssertInconclusiveException>()
                .WithMessage($"*Supply SingleStepTests/65816 at {W65C816SingleStepFile.Pin} as docs\\Development.md describes.")
                .Which.Message.Should().NotContainAny("Fetch", "download");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  An absent manifest or an omitted entry cannot hide an invalid requested fixture path.
    /// </summary>
    /// <param name="missingManifest">Whether the manifest itself is absent.</param>
    /// <param name="dangling">Whether the fixture path is a dangling link instead of a directory.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void RejectsInvalidUnindexedFixture(bool missingManifest, bool dangling)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            if (missingManifest)
            {
                File.Delete(Path.Join(root, "manifest.json"));
            }
            else
            {
                WritePartialManifest(root);
            }

            string path = Path.Join(root, "v1", "ea.e.json");
            File.Delete(path);
            if (dangling)
            {
                CreateFileLink(path, "missing-target");
            }
            else
            {
                Directory.CreateDirectory(path);
            }

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);
            read.Should().Throw<InvalidDataException>()
                .WithMessage($"W65C816 cache entry is not a regular file: {path}.");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A present file cannot stand in for a directory in the cache layout.
    /// </summary>
    /// <param name="component">The directory component occupied by a file.</param>
    [TestMethod]
    [DataRow("cache")]
    [DataRow("pin")]
    [DataRow("v1")]
    public void NonDirectoryCacheComponentFailsInsteadOfSkipping(string component)
    {
        DirectoryInfo temp = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string cache = Path.Join(temp.FullName, "cache");
            string root = Path.Join(cache, W65C816SingleStepFile.Pin);
            string blocked = component switch
            {
                "cache" => cache,
                "pin" => root,
                _ => Path.Join(root, "v1")
            };

            Directory.CreateDirectory(Path.GetDirectoryName(blocked)
                ?? throw new InvalidOperationException("Expected a parent for the synthetic cache entry."));

            File.WriteAllBytes(blocked, []);

            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache);
            read.Should().Throw<InvalidDataException>().WithMessage($"W65C816 cache component is not a directory: {blocked}.");
        }
        finally
        {
            temp.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A directory link works while its target exists and fails, rather than skipping, once the target is gone.
    /// </summary>
    /// <param name="component">The cache directory component to replace with a link.</param>
    [TestMethod]
    [DataRow("cache")]
    [DataRow("pin")]
    [DataRow("v1")]
    public void CacheDirectoryLinkMustResolve(string component)
    {
        DirectoryInfo temp = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string cache = Path.Join(temp.FullName, "cache");
            string root = WriteCache(cache);
            string link = component switch
            {
                "cache" => cache,
                "pin" => root,
                _ => Path.Join(root, "v1")
            };

            string target = Path.Join(temp.FullName, "target");
            Directory.Move(link, target);
            CreateDirectoryLink(link, target);
            try
            {
                ReadSyntheticFixture("ea", 'e', cache).Should().BeEmpty();
                Directory.Delete(target, recursive: true);

                Action read = () => ReadSyntheticFixture("ea", 'e', cache);
                read.Should().Throw<InvalidDataException>()
                    .WithMessage($"W65C816 cache component is not a directory: {link}.");
            }
            finally
            {
                if (OperatingSystem.IsWindows())
                {
                    Directory.Delete(link);
                }
                else
                {
                    File.Delete(link);
                }
            }
        }
        finally
        {
            temp.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Rejects malformed opcodes before consulting the cache.
    /// </summary>
    /// <param name="opcode">The invalid opcode string.</param>
    [TestMethod]
    [DataRow(" a")]
    [DataRow("a ")]
    [DataRow("\ta")]
    [DataRow("\uFF45a")]
    public void RejectsOpcodeWithoutTwoAsciiHexDigits(string opcode)
    {
        string missingCache = Path.Join(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
        Action read = () => W65C816SingleStepFile.ReadFixture(opcode, 'e', missingCache);

        read.Should().Throw<ArgumentException>().WithParameterName("opcode");
    }

    /// <summary>
    ///  Rejects a fixture whose file length disagrees with the manifest, even when its hash matches.
    /// </summary>
    /// <param name="pinnedSize">The blob size declared in the manifest.</param>
    /// <param name="hasBytes">Whether the cached fixture has three bytes or is empty.</param>
    [TestMethod]
    [DataRow(0, true)]
    [DataRow(3, false)]
    public void RejectsUnderAndOversizedCachedFixture(int pinnedSize, bool hasBytes)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string sha = hasBytes ? LfBlobHash : EmptyBlobHash;
            WriteCache(cache.FullName, hasBytes ? "[]\n"u8.ToArray() : [], sha, pinnedSize);
            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName, sha, pinnedSize);

            read.Should().Throw<InvalidDataException>()
                .WithMessage($"Pinned fixture size mismatch: v1/ea.e.json (expected {pinnedSize} bytes, found {(hasBytes ? 3 : 0)}).");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A pinned blob must have a nonnegative integer size that fits in a byte array.
    /// </summary>
    /// <param name="sizeProperty">The missing or malformed manifest size property.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow(",\"size\":null")]
    [DataRow(",\"size\":-1")]
    [DataRow(",\"size\":\"0\"")]
    [DataRow(",\"size\":0.5")]
    [DataRow(",\"size\":2147483647")]
    public void RejectsInvalidManifestBlobSize(string sizeProperty)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            File.WriteAllText(
                Path.Join(root, "manifest.json"),
                $$"""{"pin":"{{W65C816SingleStepFile.Pin}}","files":[{"path":"v1/ea.e.json","sha":"{{EmptyBlobHash}}"{{sizeProperty}}}]}""");

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);
            read.Should().Throw<InvalidDataException>().WithMessage("Invalid W65C816 manifest size for v1/ea.e.json.");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Returns bytes only when their Git blob hash matches the pinned manifest entry.
    /// </summary>
    /// <param name="opcode">The opcode in upper or lower case.</param>
    /// <param name="corrupt">Whether to corrupt the cached bytes.</param>
    [TestMethod]
    [DataRow("ea", false)]
    [DataRow("EA", false)]
    [DataRow("ea", true)]
    public void VerifiesCachedFixtureHash(string opcode, bool corrupt)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            WriteCache(cache.FullName, corrupt ? "xx\n"u8.ToArray() : [], corrupt ? LfBlobHash : EmptyBlobHash);
            if (corrupt)
            {
                Action read = () => ReadSyntheticFixture(opcode, 'e', cache.FullName, LfBlobHash, 3);

                read.Should().Throw<InvalidDataException>().WithMessage("*Git blob hash mismatch*");
            }
            else
            {
                Func<byte[]> read = () => ReadSyntheticFixture(opcode, 'e', cache.FullName);
                read.Should().NotThrow().Which.Should().BeEmpty();
            }
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  The default reader rejects a same-pin manifest and fixture that agree with each other but not the pin.
    /// </summary>
    [TestMethod]
    public void RejectsSelfConsistentForgedCache()
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            WriteCache(cache.FullName, "[]\n"u8.ToArray(), LfBlobHash);
            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName);

            read.Should().Throw<InvalidDataException>()
                .WithMessage("W65C816 manifest metadata does not match the pinned tree for v1/ea.e.json.");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Even unrequested entries must match the pinned tree, without requiring the cache to be complete.
    /// </summary>
    /// <param name="path">A canonical path from the pinned tree.</param>
    /// <param name="sha">The manifest's Git blob SHA-1.</param>
    /// <param name="size">The manifest's blob size.</param>
    /// <param name="trusted">Whether the row matches the pinned metadata.</param>
    [TestMethod]
    [DataRow("LICENCE", "1ec4f0ecaa6b575b3fbbadf17f526c6d424cbf68", 1082, true)]
    [DataRow("LICENCE", "1ec4f0ecaa6b575b3fbbadf17f526c6d424cbf68", 1083, false)]
    [DataRow("LICENCE", EmptyBlobHash, 1082, false)]
    [DataRow("v1/ea.e.json", "1e55697439b94cd13b3e272c3f4bf8713e545a80", 3820972, true)]
    public void ChecksAllManifestRowsAgainstPinnedMetadata(string path, string sha, int size, bool trusted)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            File.Delete(Path.Join(root, "v1", "ea.e.json"));
            File.WriteAllText(
                Path.Join(root, "manifest.json"),
                JsonSerializer.Serialize(new
                {
                    pin = W65C816SingleStepFile.Pin,
                    files = new[] { new { path, sha, size } }
                }));

            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName);
            if (trusted)
            {
                read.Should().Throw<AssertInconclusiveException>()
                    .WithMessage(path == "LICENCE" ? "*is not listed*" : "*is absent*");
            }
            else
            {
                read.Should().Throw<InvalidDataException>()
                    .WithMessage($"W65C816 manifest metadata does not match the pinned tree for {path}.");
            }
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Invalid hashes and duplicate manifest entries fail rather than being treated as an absent fixture.
    /// </summary>
    /// <param name="entries">The invalid file entries.</param>
    [TestMethod]
    [DataRow("""{"path":"v1/ea.e.json","size":0}""")]
    [DataRow("""{"path":"v1/ea.e.json","size":0,"sha":"bad"}""")]
    [DataRow("""{"path":"v1/ea.e.json","size":0,"sha":"e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"},{"path":"v1/ea.e.json","size":0,"sha":"e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"}""")]
    public void RejectsMalformedOrDuplicateManifestEntries(string entries)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = Path.Join(cache.FullName, W65C816SingleStepFile.Pin);
            Directory.CreateDirectory(root);
            File.WriteAllText(
                Path.Join(root, "manifest.json"),
                $$"""{"pin":"{{W65C816SingleStepFile.Pin}}","files":[{{entries}}]}""");

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);

            read.Should().Throw<InvalidDataException>();
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A canonical path cannot conceal an invalid path in the same manifest entry.
    /// </summary>
    [TestMethod]
    public void RejectsDuplicateManifestProperty()
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            File.WriteAllText(
                Path.Join(root, "manifest.json"),
                $$"""{"pin":"{{W65C816SingleStepFile.Pin}}","files":[{"path":"../ea.e.json","path":"v1/ea.e.json","sha":"{{EmptyBlobHash}}","size":0}]}""");

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);
            read.Should().Throw<JsonException>();
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  An invalid string in an unused manifest field must not turn a missing entry into a skip.
    /// </summary>
    [TestMethod]
    public void RejectsMalformedUtf8InManifest()
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            byte[] manifest = Encoding.UTF8.GetBytes(
                $$"""{"pin":"{{W65C816SingleStepFile.Pin}}","files":[],"ignored":"@"}""");

            manifest[Array.IndexOf(manifest, (byte)'@')] = 0xff;
            File.WriteAllBytes(Path.Join(root, "manifest.json"), manifest);
            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);
            read.Should().Throw<JsonException>();
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  The manifest validates ignored strings and names, but accepts paired escapes and a UTF-8 preamble.
    /// </summary>
    /// <param name="metadata">The ignored JSON object containing escaped text.</param>
    /// <param name="valid">Whether all of its escapes form valid Unicode.</param>
    [TestMethod]
    [DataRow("""{"unused":"\uD800"}""", false)]
    [DataRow("""{"\uDC00":null}""", false)]
    [DataRow("""{"\uD83D\uDC00":"\uD83D\uDC00"}""", true)]
    public void ChecksManifestEscapedUnicode(string metadata, bool valid)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string manifest = Path.Join(WriteCache(cache.FullName), "manifest.json");
            byte[] bytes = Encoding.UTF8.GetBytes(
                $$"""{"pin":"{{W65C816SingleStepFile.Pin}}","files":[{"path":"v1/ea.e.json","sha":"{{EmptyBlobHash}}","size":0}],"metadata":{{metadata}}}""");

            File.WriteAllBytes(manifest, [.. Encoding.UTF8.Preamble, .. bytes]);
            if (valid)
            {
                ReadSyntheticFixture("ea", 'e', cache.FullName).Should().BeEmpty();
            }
            else
            {
                Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);
                read.Should().Throw<JsonException>();
            }
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A directory in place of a manifest or fixture is invalid, not missing external data.
    /// </summary>
    /// <param name="manifest">Whether to obstruct the manifest instead of the fixture.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CacheDirectoryAtFilePathIsNotReportedAsMissing(bool manifest)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            string path = manifest ? Path.Join(root, "manifest.json") : Path.Join(root, "v1", "ea.e.json");
            File.Delete(path);
            Directory.CreateDirectory(path);

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);
            read.Should().Throw<InvalidDataException>().WithMessage($"W65C816 cache entry is not a regular file: {path}.");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A manifest path other than a canonical fixture or the upstream licence is invalid, not an omitted fixture.
    /// </summary>
    /// <param name="path">The non-canonical manifest path.</param>
    [TestMethod]
    [DataRow("v1\\ea.e.json")]
    [DataRow("v1/EA.e.json")]
    [DataRow("V1/ea.e.json")]
    [DataRow("v1/ea.E.json")]
    [DataRow("./v1/ea.e.json")]
    [DataRow("v1//ea.e.json")]
    [DataRow("/v1/ea.e.json")]
    [DataRow("v1/ea.e.json ")]
    [DataRow("v1/ea.x.json")]
    [DataRow("v1/e.e.json")]
    [DataRow("v1/eaa.e.json")]
    [DataRow("licence")]
    public void RejectsNonCanonicalManifestPath(string path)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            File.WriteAllText(
                Path.Join(root, "manifest.json"),
                JsonSerializer.Serialize(new
                {
                    pin = W65C816SingleStepFile.Pin,
                    files = new[] { new { path, sha = EmptyBlobHash, size = 0 } }
                }));

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);

            read.Should().Throw<InvalidDataException>().WithMessage($"Invalid W65C816 manifest path: {path}.");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A linked manifest or fixture is readable while its target exists and invalid, not missing, once dangling.
    /// </summary>
    /// <param name="manifest">Whether to replace the manifest instead of the fixture.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CacheFileLinkMustResolve(bool manifest)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            byte[] bytes = "[]\n"u8.ToArray();
            string root = WriteCache(cache.FullName, bytes, LfBlobHash);
            string path = manifest ? Path.Join(root, "manifest.json") : Path.Join(root, "v1", "ea.e.json");
            string target = path + ".target";
            File.Move(path, target);
            CreateFileLink(path, Path.GetFileName(target));

            ReadSyntheticFixture("ea", 'e', cache.FullName, LfBlobHash, bytes.Length).Should().Equal(bytes);
            File.Delete(target);
            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName, LfBlobHash, bytes.Length);

            read.Should().Throw<InvalidDataException>().WithMessage($"W65C816 cache entry is not a regular file: {path}.");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A Unix file link to a directory or FIFO is invalid, and must not be opened or reported missing.
    /// </summary>
    /// <param name="fifo">Whether the link targets a FIFO instead of a directory.</param>
    /// <param name="omitted">Whether the manifest omits the requested fixture.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    [Timeout(10000)]
    public void RejectsLinksToNonRegularUnixCacheFiles(bool fifo, bool omitted)
    {
        if (!OperatingSystem.IsLinux() && !OperatingSystem.IsMacOS())
        {
            Assert.Inconclusive("Unix cache file types only.");
        }

        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            if (omitted)
            {
                WritePartialManifest(root);
            }

            string path = Path.Join(root, "v1", "ea.e.json");
            string target = Path.Join(cache.FullName, "target");
            if (fifo)
            {
                ProcessStartInfo start = new("mkfifo", [target]);
                using Process process = Process.Start(start) ?? throw new InvalidOperationException("Could not start mkfifo.");
                process.WaitForExit();
                process.ExitCode.Should().Be(0);
            }
            else
            {
                Directory.CreateDirectory(target);
            }

            File.Delete(path);
            File.CreateSymbolicLink(path, target);

            Action read = () => ReadSyntheticFixture("ea", 'e', cache.FullName);
            read.Should().Throw<InvalidDataException>()
                .WithMessage($"W65C816 cache entry is not a regular file: {path}.");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Parent segments in the cache root are removed before any check, so reported paths are the ones checked.
    /// </summary>
    [TestMethod]
    public void NormalizesCacheRootBeforeChecking()
    {
        DirectoryInfo temp = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string cache = Path.Join(temp.FullName, "cache");
            string root = WriteCache(cache);
            File.Delete(Path.Join(root, "v1", "ea.e.json"));

            Action read = () => ReadSyntheticFixture(
                "ea",
                'e',
                Path.Join(temp.FullName, "absent", "..", ".", "cache"));

            read.Should().Throw<AssertInconclusiveException>().WithMessage($"*({root})*")
                .Which.Message.Should().NotContain($"{Path.DirectorySeparatorChar}absent{Path.DirectorySeparatorChar}");
        }
        finally
        {
            temp.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  On Linux and macOS, a parent segment after a directory link names the lexical directory for the type probe and
    ///  open alike, not the link target's parent.
    /// </summary>
    [TestMethod]
    public void ParentSegmentAfterLinkUsesLexicalCacheOnUnix()
    {
        if (!OperatingSystem.IsLinux() && !OperatingSystem.IsMacOS())
        {
            Assert.Inconclusive("Unix path resolution only; Windows resolves parent segments lexically.");
        }

        DirectoryInfo temp = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            WriteCache(Path.Join(temp.FullName, "lexical"));
            string physical = Path.Join(temp.FullName, "physical", "deep");
            Directory.CreateDirectory(physical);
            string link = Path.Join(temp.FullName, "link");
            Directory.CreateSymbolicLink(link, physical);

            Func<byte[]> read = () => ReadSyntheticFixture("ea", 'e', Path.Join(link, "..", "lexical"));

            read.Should().NotThrow().Which.Should().BeEmpty();
        }
        finally
        {
            temp.Delete(recursive: true);
        }
    }

    private static W65C816Cycle ReadCycleFixture(string cycle)
    {
        const string state = """{"pc":0,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]}""";
        string fixture = $$"""[{"name":"sample","initial":{{state}},"final":{{state}},"cycles":[{{cycle}}]}]""";
        return W65C816SingleStepFile.Read(Encoding.UTF8.GetBytes(fixture))[0].Cycles[0];
    }

    private static void CreateFileLink(string path, string target)
    {
        try
        {
            File.CreateSymbolicLink(path, target);
        }
        catch (Exception exception) when (exception is UnauthorizedAccessException or IOException)
        {
            Assert.Inconclusive($"Symbolic links are unavailable: {exception.Message}");
        }
    }

    private static void CreateDirectoryLink(string path, string target)
    {
        if (!OperatingSystem.IsWindows())
        {
            Directory.CreateSymbolicLink(path, target);
            return;
        }

        // Junctions exercise the Windows directory reparse point even without symlink privileges.
        ProcessStartInfo start = new("cmd.exe", "/d /v:off /c mklink /J \"%RETROCORE_TEST_LINK%\" \"%RETROCORE_TEST_TARGET%\"")
        {
            UseShellExecute = false,
            RedirectStandardError = true
        };

        start.Environment["RETROCORE_TEST_LINK"] = path;
        start.Environment["RETROCORE_TEST_TARGET"] = target;
        using Process process = Process.Start(start) ?? throw new InvalidOperationException("Could not start mklink.");
        string error = process.StandardError.ReadToEnd();
        process.WaitForExit();
        if (process.ExitCode != 0)
        {
            Assert.Inconclusive($"Junctions are unavailable: {error}");
        }
    }

    private static string WriteCache(string cache, byte[]? bytes = null, string hash = EmptyBlobHash, int? pinnedSize = null)
    {
        string root = Path.Join(cache, W65C816SingleStepFile.Pin);
        Directory.CreateDirectory(Path.Join(root, "v1"));
        bytes ??= [];
        File.WriteAllBytes(Path.Join(root, "v1", "ea.e.json"), bytes);
        File.WriteAllText(Path.Join(root, "manifest.json"), JsonSerializer.Serialize(new
        {
            pin = W65C816SingleStepFile.Pin,
            files = new[] { new { path = "v1/ea.e.json", sha = hash, size = pinnedSize ?? bytes.Length } }
        }));

        return root;
    }

    private static byte[] ReadSyntheticFixture(
        string opcode,
        char mode,
        string? cache = null,
        string sha = EmptyBlobHash,
        int size = 0)
    {
        Dictionary<string, (string Sha, int Size)> trustedFiles = new(StringComparer.Ordinal)
        {
            ["v1/ea.e.json"] = (sha, size),
            ["v1/ea.n.json"] = (EmptyBlobHash, 0),
            ["v1/00.e.json"] = (EmptyBlobHash, 0),
            ["LICENCE"] = (EmptyBlobHash, 0)
        };

        return W65C816SingleStepFile.ReadSyntheticFixture(opcode, mode, cache, trustedFiles);
    }

    private static void WritePartialManifest(string root)
    {
        File.WriteAllText(
            Path.Join(root, "manifest.json"),
            $$"""{"pin":"{{W65C816SingleStepFile.Pin}}","files":[{"path":"LICENCE","sha":"{{EmptyBlobHash}}","size":0},{"path":"v1/ea.n.json","sha":"{{EmptyBlobHash}}","size":0},{"path":"v1/00.e.json","sha":"{{EmptyBlobHash}}","size":0}]}""");
    }
}
