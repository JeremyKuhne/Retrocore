// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Media;
using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's sources for SOS's drivers, in <c>Sos/Drivers</c>: each builds the driver's code as the
///  drivers' disks hold it, with the same relocation table and comment.
/// </summary>
/// <remarks>
///  <para>
///   A driver's code is assembled for address 0, as SOS.DRIVER stores it, after its comment record when it has one.
///   The words SOS relocates are those that move when the driver is assembled elsewhere. A digest pins each build, so
///   no disk is needed; with Apple's disks (<c>RETROCORE_APPLE3_DISKS</c>), each also compares with the driver on that
///   disk, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class SosDriverSourceTests
{
    private const string Basic = "Apple3BusBasic1.23.dsk";
    private const string Utilities = "Apple3SOS1.3SysUtils.dsk";
    private const string Basic13 = "APPLE-3-WAP-bsb-19a.dsk";
    private const string BasicQuark = "Apple3BusBasic.dsk";
    private const string Basic10 = "Apple3BusBasic1.0.dsk";
    private const string Demo = "Apple3SystemDemoUnProtected.dsk";
    private const string Utilities10 = "Apple3SOS1.0SysUtils.dsk";
    private const string Utilities11 = "Apple3SOS1.1SysUtils.dsk";
    private const string Pascal = "Apple3Pascal1.1Disk1.dsk";

    // Titan's startup disk, whose RAMDISK.DRIVER is a driver code file for the System Configuration Program.
    private const string Titan = "Titan III Plus IIe Startup Disk.dsk";

    // Release 1.30 of Apple's drivers, as driver code files for the System Configuration Program.
    private const string NewDrivers = "REVISION.A01.dsk";

    /// <summary>
    ///  Each driver build's code matches its digest.
    /// </summary>
    /// <param name="folder">The driver's folder, which holds its root of the same name.</param>
    /// <param name="version">The release to build, or 0 for the source's default.</param>
    /// <param name="disk">The disk that has this build.</param>
    /// <param name="device">The driver's first device.</param>
    /// <param name="hash">The SHA-256 of the driver's code.</param>
    /// <param name="length">The driver's code length.</param>
    [TestMethod]
    [DynamicData(nameof(Builds))]
    public void DriverMatchesItsDigest(string folder, int version, string disk, string device, string hash, int length)
    {
        _ = disk;
        _ = device;
        (byte[] Code, int[] Relocations, string Comment) driver = Build(folder, version, length);
        Convert.ToHexString(SHA256.HashData(driver.Code)).Should().Be(hash);
    }

    /// <summary>
    ///  With Apple's disk, each driver build compares with that disk's driver: code, relocations and comment.
    /// </summary>
    /// <param name="folder">The driver's folder.</param>
    /// <param name="version">The release to build, or 0 for the source's default.</param>
    /// <param name="disk">The disk that has this build.</param>
    /// <param name="device">The driver's first device.</param>
    /// <param name="hash">The SHA-256 of the driver's code.</param>
    /// <param name="length">The driver's code length.</param>
    [TestMethod]
    [DynamicData(nameof(Builds))]
    public void DriverMatchesTheDisk(string folder, int version, string disk, string device, string hash, int length)
    {
        _ = hash;
        SosDriver expected = Shipped(disk, device);
        (byte[] Code, int[] Relocations, string Comment) actual = Build(folder, version, length);

        int first = actual.Code.AsSpan().CommonPrefixLength(expected.Code);
        first.Should().Be(expected.Code.Length, $"the first difference is at offset ${first:X4}");
        actual.Code.Should().HaveCount(expected.Code.Length);
        actual.Relocations.Should().Equal(expected.Relocations);
        actual.Comment.Should().Be(expected.Comment);
    }

    /// <summary>
    ///  Each driver's sources pass the documentation lint as the editor runs it.
    /// </summary>
    /// <param name="folder">The driver's folder.</param>
    /// <param name="version">Unused.</param>
    /// <param name="disk">Unused.</param>
    /// <param name="device">Unused.</param>
    /// <param name="hash">Unused.</param>
    /// <param name="length">Unused.</param>
    [TestMethod]
    [DynamicData(nameof(Builds))]
    public void DriverDocumentationIsClean(string folder, int version, string disk, string device, string hash, int length)
    {
        _ = (version, disk, device, hash, length);
        SourceAnalysis analysis = SourceAnalysis.Assemble(SourcePath(folder), _ => null);
        DocumentationResolver resolver = new(
            analysis.Documentation,
            [],
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        List<string> problems = [.. resolver.Lint()
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Order()];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  Gets the driver builds: folder, version, disk, device, and the digest and length of its code.
    /// </summary>
    public static IEnumerable<object[]> Builds =>
    [
        ["Console", 0, Utilities, ".CONSOLE", "253233F62F018CC414979EB3E20697AE18F464B3E7725858177FE483692E373E", 4003],
        ["Console", 130, Basic, ".CONSOLE", "DBA2F45DE8826D6FC190B7378250B772B33546403DEFB387FFCA516C38E01DC3", 4007],
        ["Console", 112, Demo, ".CONSOLE", "67CC7704B66CF1F3A75F9342073CE6CA48148A74C738A472ABA2A699859C0497", 3974],
        ["Console10", 0, Utilities10, ".CONSOLE", "5ED7E6988A7213973397F29F47FD2C47C47829797836FA5D292DD0AE0332AEDD", 3988],
        ["Rs232", 0, Basic, ".RS232", "41DCCD6404C16C93BFFFF07C5EFE73EA5BE3810F00B98D7FD4FB4D204B45EA2A", 1887],
        ["Rs232", 101, Demo, ".RS232", "FB0C7582812B4F18EB29F7F6CD37491B30DA707F9028964298895FD510A8B56D", 1884],
        ["Printer", 0, Basic, ".PRINTER", "4AF9B8303D91AB816F53C8BB0AD3F2BF0EDE4901E97573CF9EC8427A371AE77A", 746],
        ["Printer", 130, Basic13, ".PRINTER", "C6E8CB94F0C32F0AC14A5AFF99B18520EA4DF6207F42DACEE15CB96BC162B16C", 740],
        ["Printer", 100, Basic10, ".PRINTER", "35B1A1B560FDBD0C5FCB65C3797FF06FF19BA37D7736E17688726E91A20E149C", 720],
        ["Parallel", 0, Pascal, ".PRINTER", "346CF9CA00563F82BE7CF79114F8AA2C046923EED0A06ED528FF0697480C72FA", 886],
        ["Profile", 0, Utilities, ".PROFILE", "B6AEBBA0490D3091553CA7998EC8F0183A741F608FC02AC69CCF2B4FF08BBDFB", 1981],
        ["ProfileCache", 0, BasicQuark, ".PROFILE", "83274A5BB094B0203C26ABC79E49E42B3E80935CB5B66900A75CA83DC7A59BF1", 2210],
        ["Fmtd1", 0, Utilities, ".FMTD1", "C8719107C4D9A6376F4ABFE673774CE4F3BA19F8B8E53922A6D396E76B83EE2E", 1127],
        ["Fmtd1", 110, Utilities11, ".FMTD1", "53D83282B491A640C144FC537516315771B5930AA42D990BF45A4B5D17BD9D91", 1188],
        ["Fmtd1", 100, Utilities10, ".FMTD1", "EAFC982EBAABB1B4D8D7F6138770DE80C770815B2D5942D2C72F01B3015559BE", 1188],
        ["Audio", 0, Basic, ".AUDIO", "C01264A4BD4AEE7EBE07D92F163518CBC7837BF79A32CFBC9575699D34DB13E2", 552],
        ["Grafix", 0, Basic, ".GRAFIX", "390AAA55691B29F435235AE8DCA2D4132B50A62316FA8FCD4A062CC1CE4C5896", 4513],
        ["Grafix", 110, Demo, ".GRAFIX", "A91F9D162C035FF487ADD98752FB3A159C03B11FFE22A04E27C1BD3329169964", 4508],
        ["Grafix10", 0, Basic10, ".GRAFIX", "07011D72860115582B06C1332B06619529AB209482C000FF9DC55F933B2ECC9B", 3958],
        ["Silentype", 0, Basic, ".SILENTYPE", "9D2AF575EEBB97A1D3F28ECB13D880EB3B4AD4852A1EE9C0767A3ED0F331790A", 3756],
        ["Silentype", 100, Basic10, ".SILENTYPE", "2C47757ACAA4DBDF7DD276449D1A641982C68B0F20E83FE067C9C68FBE72F343", 3676],
        ["Tclock", 0, NewDrivers, ".TCLOCK", "C163F71BBEBC9E295010EB87BFB92C9E80EFBE5656D83D2F8EF2E9F48577AAF1", 846],
        ["Ram", 0, Utilities, ".RAM", "B66781AB32607257F05FEA51A0C670EA7AD457872E54F9DA47434260EC8E66CF", 1400],
        ["TitanRam", 0, Titan, ".RAM", "95E6F902D442CF9C333FE85AB1E90E2F7A542CC670BDAAF49AF156477668ACC4", 12944],
    ];

    /// <summary>
    ///  Reads a driver from a disk: from its SOS.DRIVER, or from a driver code file on the disks that have the driver
    ///  only there.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="device">The driver's first device.</param>
    /// <returns>The driver.</returns>
    internal static SosDriver Shipped(string disk, string device)
    {
        SosVolume volume = SosVolumeTests.Volume(disk);
        return disk switch
        {
            Titan => SosDriverCodeFile.Read(volume.ReadFile("RAMDISK.DRIVER")),
            NewDrivers => SosDriverCodeFile.Read(Blocks(disk).Read("NEW.DRIVERS/TCLOCK.DRIVER")),
            _ => SosDriverFile.Read(volume.ReadFile("SOS.DRIVER")).Drivers.Single(driver => driver.Name == device)
        };
    }

    // The disk as ProDOS's volume reader has it, which goes into subdirectories.
    private static ProDosVolume Blocks(string disk)
    {
        byte[] image = File.ReadAllBytes(Path.Join(SosVolumeTests.Disks, disk));
        List<byte> blocks = [];
        for (int block = 0; block < image.Length / SosVolume.BlockSize; block++)
        {
            blocks.AddRange(DiskBlocks.Read(image, proDosOrder: false, block));
        }

        return ProDosVolume.Read(blocks.ToArray());
    }

    // Assembles the driver at two origins: its code from the first, and the words that move between them.
    private static (byte[] Code, int[] Relocations, string Comment) Build(string folder, int version, int length)
    {
        (byte[] code, string comment) = Code(Assemble(folder, version, 0), length);
        (byte[] moved, _) = Code(Assemble(folder, version, 0x1000), length);
        List<int> relocations = [];
        for (int offset = 1; offset < code.Length; offset++)
        {
            if ((byte)(moved[offset] - code[offset]) == 0x10 && moved[offset - 1] == code[offset - 1])
            {
                relocations.Add(offset - 1);
            }
        }

        return (code, [.. relocations], comment);
    }

    // The code: its length after the comment record ($FFFF, the comment's length and its text) when there is one.
    // The source must emit nothing past it.
    private static (byte[] Code, string Comment) Code(AssemblyResult result, int length)
    {
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        int start = 0;
        string comment = "";
        if (bytes[0] == 0xFF && bytes[1] == 0xFF)
        {
            int size = bytes[2] | (bytes[3] << 8);
            comment = Encoding.ASCII.GetString(bytes.Slice(4, size));
            start = 4 + size;
        }

        int end = result.SourceMap.Where(entry => entry.Section == 0).Max(entry => entry.Offset + entry.Size);
        end.Should().BeLessThanOrEqualTo(start + length, "the source ends where the driver does");
        return (bytes.Slice(start, length).ToArray(), comment);
    }

    /// <summary>
    ///  Assembles a driver from the SDK's source.
    /// </summary>
    /// <param name="folder">The driver's folder, which holds its root of the same name.</param>
    /// <param name="version">The release to build, or 0 for the source's default.</param>
    /// <param name="origin">Where the driver's code starts, after its comment record.</param>
    /// <returns>The assembly.</returns>
    internal static AssemblyResult Assemble(string folder, int version, int origin)
    {
        string root = SourcePath(folder);
        string text = File.ReadAllText(root);
        string path = root;
        if (version != 0)
        {
            path = Path.Join(Path.GetDirectoryName(root), $"_{folder}{version}.asm");
            text = $"VERSION = {version}\n.include \"{Path.GetFileName(root)}\"\n";
        }

        return new Assembler.Assembler().Assemble(
            new AssemblySource(text, path),
            new AssemblyOptions(ProcessorVariant.Mos6502, origin, 0x8000)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });
    }

    // The test inputs' copy when the project links one, otherwise the repository's.
    private static string SourcePath(string folder)
    {
        string input = Path.Join(AppContext.BaseDirectory, "Inputs", "Apple3", "Sos", "Drivers", folder, folder + ".asm");
        if (File.Exists(input)) { return Path.GetFullPath(input); }

        string? root = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        if (root is null) { Assert.Inconclusive($"{folder}.asm is not in the test inputs or the repository."); }

        return Path.GetFullPath(Path.Join(root, "src", "Retrocore.Machines.Apple3", "Roms", "Sos", "Drivers", folder, folder + ".asm"));
    }
}
