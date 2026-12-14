// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json;

namespace Retrocore.Tests;

/// <summary>
///  Tests the W65C816 fixture loader and trace format.
/// </summary>
[TestClass]
public sealed class W65C816SingleStepFileTests
{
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
    ///  Rejects output strings that do not use the documented fixture pin and RWB alphabets.
    /// </summary>
    /// <param name="outputs">The invalid cycle output string.</param>
    [TestMethod]
    [DataRow("d--q----")]
    [DataRow("d---e---")]
    public void RejectsMalformedCycleOutput(string outputs)
    {
        string fixture =
            $$"""[{"name":"sample","initial":{"pc":0,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]},"final":{"pc":0,"s":0,"p":0,"a":0,"x":0,"y":0,"dbr":0,"d":0,"pbr":0,"e":0,"ram":[]},"cycles":[[0,0,"{{outputs}}"]]}]""";

        Action read = () => W65C816SingleStepFile.Read(Encoding.UTF8.GetBytes(fixture));

        read.Should().Throw<InvalidDataException>();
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
            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName);

            read.Should().Throw<InvalidDataException>().WithMessage("*manifest pin*");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Missing external data is Inconclusive, whether the manifest, entry or file is absent.
    /// </summary>
    /// <param name="missing">The missing cache component.</param>
    [TestMethod]
    [DataRow("manifest")]
    [DataRow("entry")]
    [DataRow("fixture")]
    public void MissingFixtureIsInconclusive(string missing)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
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
                case "fixture":
                    File.Delete(Path.Join(root, "v1", "ea.e.json"));
                    break;
            }

            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName);

            read.Should().Throw<AssertInconclusiveException>().WithMessage("*Fetch-W65C816Tests.ps1*");
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  Returns bytes only when their Git blob hash matches the pinned manifest entry.
    /// </summary>
    /// <param name="corrupt">Whether to corrupt the cached bytes.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void VerifiesCachedFixtureHash(bool corrupt)
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            if (corrupt)
            {
                File.WriteAllText(Path.Join(root, "v1", "ea.e.json"), "corrupt");
                Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName);

                read.Should().Throw<InvalidDataException>().WithMessage("*Git blob hash mismatch*");
            }
            else
            {
                W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName).Should().BeEmpty();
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
    [DataRow("""{"path":"v1/ea.e.json"}""")]
    [DataRow("""{"path":"v1/ea.e.json","sha":"bad"}""")]
    [DataRow("""{"path":"v1/ea.e.json","sha":"e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"},{"path":"v1/ea.e.json","sha":"e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"}""")]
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

            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName);

            read.Should().Throw<InvalidDataException>();
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A directory at a fixture's file path is invalid cache data, not a missing external fixture.
    /// </summary>
    [TestMethod]
    public void FixtureDirectoryIsNotReportedAsMissing()
    {
        DirectoryInfo cache = Directory.CreateTempSubdirectory("retrocore-w65c816-");
        try
        {
            string root = WriteCache(cache.FullName);
            string fixture = Path.Join(root, "v1", "ea.e.json");
            File.Delete(fixture);
            Directory.CreateDirectory(fixture);

            Action read = () => W65C816SingleStepFile.ReadFixture("ea", 'e', cache.FullName);

            read.Should().Throw<UnauthorizedAccessException>();
        }
        finally
        {
            cache.Delete(recursive: true);
        }
    }

    private static string WriteCache(string cache)
    {
        string root = Path.Join(cache, W65C816SingleStepFile.Pin);
        Directory.CreateDirectory(Path.Join(root, "v1"));
        File.WriteAllBytes(Path.Join(root, "v1", "ea.e.json"), []);
        File.WriteAllText(Path.Join(root, "manifest.json"), JsonSerializer.Serialize(new
        {
            pin = W65C816SingleStepFile.Pin,
            files = new[] { new { path = "v1/ea.e.json", sha = "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391" } }
        }));

        return root;
    }
}
