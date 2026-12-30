// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's sources for the 64's ROMs: BASIC, 901226-01 and its part of the kernal chips 901227-01, -02 and
///  -03, the kernal, the rest of those chips, and the character ROM, 901225-01.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin each build, so no ROM is needed. With the dumps (see <see cref="C64MachineTests"/>), a build that
///   differs names its first different byte.
///  </para>
/// </remarks>
[TestClass]
public sealed class C64RomSourceTests
{
    // The documents the kernal's old names cite: Commodore's listings of 901227-01, -02 and -03, both editions of
    // Mapping the Commodore 64 and the Programmer's Reference Guide.
    private static readonly string[] s_kernalKeys = ["K64R1", "K64R2", "K64R3", "M64", "M64C", "C64PRG"];

    // The references. Fewer citations of one than this, in any build, means the check found almost none of its names:
    // each build cites M64 and M64C over 200 times and C64PRG over 100.
    private static readonly string[] s_kernalReferences = ["M64", "M64C", "C64PRG"];
    private const int MinimumReferenceCitations = 60;

    // Fewer old names than this means the check found almost none: the kernal keeps about 900.
    private const int MinimumKernalOldNames = 800;

    private static string Sources => Path.Join(BasicNames.Inputs, "Commodore", "C64");

    /// <summary>
    ///  The character ROM builds byte-identically to 901225-01.
    /// </summary>
    [TestMethod]
    public void CharactersMatchTheChip()
    {
        byte[] image = C64SdkModules.AssembleCharacters(Sources);
        image.Length.Should().Be(0x1000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == "FD0D53B8480E86163AC98998976C72CC58D5DD8EB824ED7B829774E74213B420") { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string chip = Path.Join(C64MachineTests.RomDirectory, "901225-01.u5");
        if (File.Exists(chip))
        {
            because = $"the first difference is at ${image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip)):X3}";
        }

        hash.Should().Be("FD0D53B8480E86163AC98998976C72CC58D5DD8EB824ED7B829774E74213B420", because);
    }

    /// <summary>
    ///  Each set is followed by its reversed copy, as the 64's editor expects, but for one byte: the sixth row of the
    ///  reversed @, <c>$405</c> and <c>$C05</c>, is <c>$99</c>, not <c>$9D</c>.
    /// </summary>
    [TestMethod]
    public void EachSetIsFollowedByItsReversedCopy()
    {
        byte[] image = C64SdkModules.AssembleCharacters(Sources);
        foreach (int set in (ReadOnlySpan<int>)[0x000, 0x800])
        {
            for (int i = 0; i < 0x400; i++)
            {
                byte expected = i == 5 ? (byte)0x99 : (byte)~image[set + i];
                image[set + 0x400 + i].Should().Be(expected, $"${set + 0x400 + i:X3} reverses ${set + i:X3}");
            }
        }

        image[5].Should().Be(0x62, "the @'s sixth row");
    }

    /// <summary>
    ///  BASIC builds byte-identically to 901226-01 and to its part of each kernal chip, <c>$E000-$E4AC</c> of 901227-01
    ///  and <c>$E000-$E4B6</c> of -02 and -03, which add the patch for <c>PRINT#</c>.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    /// <param name="expected">
    ///  The SHA-256 of the BASIC chip's bytes followed by BASIC's part of the kernal chip.
    /// </param>
    [TestMethod]
    [DataRow(1, "289B942C88E1A239412700037EF9C89E8C101A1AD8A658ACA42EEC46A524774D")]
    [DataRow(2, "E21B19ACC62F0ACE7EB3668EFB1C5122FBE8B98D9F24405F0C30584CA66449DE")]
    [DataRow(3, "2A00DBAD54BD37C26C6894C59722BF579845D8BE4330618E38879B39642859CA")]
    public void BasicMatchesTheChips(int revision, string expected)
    {
        (byte[] basic, byte[] kernalPart) = C64SdkModules.BuildBasic(Sources, revision);
        basic.Length.Should().Be(C64SdkModules.ChipSize);
        kernalPart.Length.Should().Be(C64SdkModules.BasicEnd(revision) - C64SdkModules.KernalChipOrigin);
        string hash = Convert.ToHexString(SHA256.HashData([.. basic, .. kernalPart]));
        if (hash == expected) { return; }

        string because = "the digest pins the chips (without their dumps the first different byte can't be named)";
        string directory = C64MachineTests.RomDirectory;
        string kernalFile = Path.Join(directory, C64Roms.KernalFile(revision));
        if (File.Exists(Path.Join(directory, "901226-01.u3")) && File.Exists(kernalFile))
        {
            int first = basic.AsSpan().CommonPrefixLength(File.ReadAllBytes(Path.Join(directory, "901226-01.u3")));
            because = first < basic.Length
                ? $"the first difference is at ${C64SdkModules.BasicOrigin + first:X4}"
                : $"the first difference is at ${C64SdkModules.KernalChipOrigin + kernalPart.AsSpan().CommonPrefixLength(File.ReadAllBytes(kernalFile)):X4}";
        }

        hash.Should().Be(expected, because);
    }

    /// <summary>
    ///  In each build of BASIC, every old name that cites Commodore's listing of the 64's BASIC (BC64), in a file the
    ///  build assembles, is one of the build's historical names, and BC64 is in the bibliography.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void BasicOldNamesFromTheListingResolve(int revision)
    {
        BasicAttribution.Bibliography.Find("BC64").Should().NotBeNull("BC64 is in docs/Bibliography.md");
        AssemblyResult result = C64SdkModules.AssembleBasic(Sources, revision);
        string[] files = result.SourceMap
            .Select(entry => entry.Location?.Path)
            .OfType<string>()
            .Where(File.Exists)
            .Select(Path.GetFullPath)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToArray();

        List<string> missing = [];
        int count = 0;
        foreach (string path in files)
        {
            foreach (DocumentationAlso also in DocumentationParser.Parse(File.ReadAllText(path), path).Comments
                .SelectMany(comment => DocumentationAlso.Of(comment.Sections))
                .Where(also => also.Sources.Contains("BC64")))
            {
                // The patch for PRINT# is only in the kernal chips 901227-02 and -03.
                if (revision == 1 && also.Name is "PPACH" or "PPACH0") { continue; }

                count++;
                if (!result.HistoricalNames.ContainsKey(also.Name))
                {
                    missing.Add($"{Path.GetFileName(path)}: {also.Name}");
                }
            }
        }

        missing.Should().BeEmpty($"each BC64 name reaches its definition:{Environment.NewLine}{string.Join(Environment.NewLine, missing)}");
        count.Should().BeGreaterThan(900, "the listing names most of BASIC's definitions");
    }

    /// <summary>
    ///  The kernal builds byte-identically to each chip from where BASIC's part ends: <c>$E4AD</c> in 901227-01,
    ///  <c>$E4B7</c> in -02 and -03.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    /// <param name="expected">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(1, "ADF0B25810AAA63F11A14C246AA3CE832A1330B40640857A45A0243FD02C3156")]
    [DataRow(2, "D0CA0C8324C80756972E6AA4FE31CEF95781706DF793299C32CC5E93517A5E4B")]
    [DataRow(3, "D762AA333EDD15A0CCD70C83998E81408A7C22BED947CB42E49497296BA12B43")]
    public void KernalMatchesTheChip(int revision, string expected)
    {
        ReadOnlySpan<byte> image = C64SdkModules.AssembleKernal(Sources, revision).Sections[0].Bytes.Span;
        int origin = C64SdkModules.BasicEnd(revision);
        image.Length.Should().Be(0x10000 - origin);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == expected) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string path = Path.Join(C64MachineTests.RomDirectory, C64Roms.KernalFile(revision));
        if (File.Exists(path))
        {
            int first = image.CommonPrefixLength(File.ReadAllBytes(path).AsSpan(origin - C64SdkModules.KernalChipOrigin));
            because = $"the first difference is at ${origin + first:X4}";
        }

        hash.Should().Be(expected, because);
    }

    /// <summary>
    ///  In each build of the kernal, every old name in a comment the build assembles cites only Commodore's listings
    ///  of the three kernals and the references (both editions of <i>Mapping the Commodore 64</i> and the
    ///  Programmer's Reference Guide), each in the bibliography, and is one of the build's historical names; and the
    ///  references are cited throughout.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void KernalOldNamesCiteItsDocuments(int revision)
    {
        AssemblyResult result = C64SdkModules.AssembleKernal(Sources, revision);
        string[] files = result.SourceMap
            .Select(entry => entry.Location?.Path)
            .OfType<string>()
            .Where(File.Exists)
            .Where(path => Path.GetFileName(path).StartsWith("Kernal", StringComparison.Ordinal))
            .Select(Path.GetFullPath)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToArray();

        files.Length.Should().Be(11, "the kernal is Kernal.asm and the ten files it includes");

        // Only the comments this build assembles: a name in another revision's branch is that revision's.
        DocumentationSet set = DocumentationSet.Create(
            [.. files.Select(path => DocumentationParser.Parse(File.ReadAllText(path), path))], result, "C64Kernal", model: null);

        List<string> wrong = [];
        int count = 0;
        Dictionary<string, int> references = s_kernalReferences.ToDictionary(key => key, _ => 0);
        foreach (DocumentationComment comment in set.Files.SelectMany(file => file.Comments).Where(set.CommentInBuild))
        {
            string name = Path.GetFileName(comment.Path);
            foreach (DocumentationAlso also in DocumentationAlso.Of(comment.Sections))
            {
                count++;
                if (also.Sources.Count == 0)
                {
                    wrong.Add($"{name}: {also.Name} cites no document");
                }

                foreach (string key in also.Sources)
                {
                    if (!s_kernalKeys.Contains(key))
                    {
                        wrong.Add($"{name}: {also.Name} cites {key}, not a kernal document");
                    }

                    if (BasicAttribution.Bibliography.Find(key) is null)
                    {
                        wrong.Add($"{name}: {also.Name} cites {key}, not in the bibliography");
                    }

                    if (references.TryGetValue(key, out int cited))
                    {
                        references[key] = cited + 1;
                    }
                }

                if (!result.HistoricalNames.ContainsKey(also.Name))
                {
                    wrong.Add($"{name}: {also.Name} is not an old name of the build");
                }
            }
        }

        wrong.Should().BeEmpty($"the kernal's old names cite its documents:{Environment.NewLine}{string.Join(Environment.NewLine, wrong)}");
        count.Should().BeGreaterThan(MinimumKernalOldNames, "the kernal keeps the listings' and the references' names");
        references.Should().AllSatisfy(reference => reference.Value.Should().BeGreaterThan(
            MinimumReferenceCitations, $"{reference.Key} gives many of the kernal's names"));
    }

    /// <summary>
    ///  The machine starts from the SDK's builds alone, with no dumps, to BASIC's banner, the bytes free and
    ///  <c>READY.</c>, on each kernal with an NTSC VIC-II and on the last with a PAL one, and runs a line typed there.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    /// <param name="model">The VIC-II.</param>
    [TestMethod]
    [DataRow(1, VicIIModel.Mos6567R8)]
    [DataRow(2, VicIIModel.Mos6567R8)]
    [DataRow(3, VicIIModel.Mos6567R8)]
    [DataRow(3, VicIIModel.Mos6569)]
    public void BootsFromTheSdkBuilds(int revision, VicIIModel model)
    {
        C64Machine machine = new(C64SdkModules.BuildRoms(revision, Sources), model);
        string[] screen = C64MachineTests.RunToReady(machine);
        string text = string.Join('\n', screen);
        text.Should().Contain("**** COMMODORE 64 BASIC V2 ****");
        text.Should().Contain("64K RAM SYSTEM  38911 BASIC BYTES FREE");
        screen.Should().Contain(line => line.StartsWith("READY.", StringComparison.Ordinal));

        C64MachineTests.Type(machine, "PRINT 6*7\r");
        machine.ReadTextScreen().Should().Contain(line => line.Trim() == "42");
    }

    /// <summary>
    ///  With the dumps, the SDK's BASIC, kernal and characters are each chip's bytes.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void SdkBuildsAreTheChips(int revision)
    {
        string directory = C64MachineTests.RomDirectory;
        string[] chips = ["901226-01.u3", C64Roms.KernalFile(revision), "901225-01.u5"];
        if (!chips.All(file => File.Exists(Path.Join(directory, file))))
        {
            Assert.Inconclusive("Set RETROCORE_C64_ROMS to a folder with MAME's c64 set unzipped as c64.");
        }

        C64Roms dumps = C64Roms.LoadFromDirectory(directory, revision);
        C64Roms built = C64SdkModules.BuildRoms(revision, Sources);
        built.Basic.SequenceEqual(dumps.Basic).Should().BeTrue("BASIC is 901226-01");
        built.Kernal.SequenceEqual(dumps.Kernal).Should().BeTrue($"the kernal is {C64Roms.KernalFile(revision)}");
        built.Characters.SequenceEqual(dumps.Characters).Should().BeTrue("the characters are 901225-01");
    }

    /// <summary>
    ///  With the dumps, the machine starts on the SDK's BASIC and characters, with the rest of each kernal chip from its
    ///  dump, to the banner, the bytes free and <c>READY.</c>, and runs a line typed there.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void BootsOnTheSdkBasic(int revision)
    {
        string directory = C64MachineTests.RomDirectory;
        string[] chips = ["901226-01.u3", C64Roms.KernalFile(revision), "901225-01.u5"];
        if (!chips.All(file => File.Exists(Path.Join(directory, file))))
        {
            Assert.Inconclusive("Set RETROCORE_C64_ROMS to a folder with MAME's c64 set unzipped as c64.");
        }

        C64Roms dumps = C64Roms.LoadFromDirectory(directory, revision);
        (byte[] basic, byte[] kernalPart) = C64SdkModules.BuildBasic(Sources, revision);
        byte[] kernal = dumps.Kernal.ToArray();
        kernalPart.CopyTo(kernal, 0);
        C64Machine machine = new(new C64Roms(basic, kernal, C64SdkModules.AssembleCharacters(Sources)));

        string[] screen = C64MachineTests.RunToReady(machine);
        string text = string.Join('\n', screen);
        text.Should().Contain("**** COMMODORE 64 BASIC V2 ****");
        text.Should().Contain("64K RAM SYSTEM  38911 BASIC BYTES FREE");
        screen.Should().Contain(line => line.StartsWith("READY.", StringComparison.Ordinal));

        C64MachineTests.Type(machine, "PRINT 6*7\r");
        machine.ReadTextScreen().Should().Contain(line => line.Trim() == "42");
    }
}
