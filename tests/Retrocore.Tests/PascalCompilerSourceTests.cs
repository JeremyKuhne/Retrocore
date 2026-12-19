// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Pascal;
using Retrocore.Pascal.Source;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's Pascal sources for Apple Pascal 1.3's, 1.2's, 1.1's and 1.0's Compilers,
///  <c>Pascal/Compiler/apple2-1.3</c>, <c>apple2-1.2</c>, <c>apple2-1.1</c> and <c>apple2-1.0</c>, and Apple III
///  Pascal 1.2's, 1.1's and 1.0's, <c>apple3-1.2</c>, <c>apple3-1.1</c> and <c>apple3-1.0</c>, with the system's globals
///  each includes from its <c>Pascal/System</c> folder.
/// </summary>
/// <remarks>
///  <para>
///   Without disks, its code's shape is pinned (<see cref="PascalCodeShape"/>): names and comments can change, the code
///   can't. With Apple Pascal 1.3's disks (<c>UCSD Pascal 1.3_1.DSK</c> to <c>_3.DSK</c>, or the WOZ images, in
///   <c>RETROCORE_APPLE2_PASCAL_DISKS</c>), it is compiled with APPLE2's Compiler, its assembled procedures assembled
///   and linked, and the result has the same segments as APPLE2's <c>SYSTEM.COMPILER</c>; that takes about two
///   minutes. 1.2's, with 1.2's disks (<c>UCSD Pascal 1.2_1.DSK</c> to <c>_3.DSK</c>), compiles with APPLE2's
///   Compiler to Apple's p-code in every procedure and its bytes but for one jump table entry (see
///   <see cref="PascalCompilerRoundTripTests.ApplePascal12CompilerRebuildsItselfButForOneJumpTableEntry"/>). 1.1's,
///   with 1.1's APPLE2 (<c>UCSD Pascal 1.1_2.dsk</c>) and 1.2's disks, compiles with 1.1's Compiler, marked as 1.2's,
///   on 1.2's 128K system to the same segments as 1.1's <c>SYSTEM.COMPILER</c>. 1.0's does the same with 1.0's APPLE2
///   (<c>UCSD Pascal 1.0_2.DSK</c>). Apple III Pascal 1.1's, with its disks in <c>RETROCORE_APPLE3_DISKS</c>, compiles
///   with its own Compiler on an emulated Apple III, from a ProFile, to the same segments as its
///   <c>SYSTEM.COMPILER</c>; Apple III Pascal 1.0's does the same with 1.0's disks, and 1.2's with 1.2's, built from
///   1.1's and the update's.
///  </para>
/// </remarks>
[TestClass]
public sealed class PascalCompilerSourceTests
{
    // The code's shape: the private named source this one was converted from had the same, which the conversion's
    // scripts checked at each step (docs/conversions/PascalCompiler13.md, PC1).
    private const string Shape = "ADDEEBC407DCE92903F16F6BAC5FB70CB0375631F274443A831609E6EE6BEB48";

    // The SHA-256 of SYSTEM.COMPILER on Apple Pascal 1.3's APPLE2.
    private const string CompilerHash = "D18595C2EA04F9B5CDD84C7EEBF3DC871FE8D850173CF86DE8339BEF2E7F0E51";

    // 1.2's code's shape, which its private named source has too (docs/conversions/PascalCompiler12.md).
    private const string Shape12 = "2FBE1E4275FDB00934000D068D6F0A3D3BD485B7AD97245508391172A5CF003A";

    // The SHA-256 of SYSTEM.COMPILER on Apple Pascal 1.2's APPLE2.
    private const string Compiler12Hash = "29483091A2FD98BA6AA8A461407E163CDD2F6D2892827EFA8A54FE3380A349EA";

    // 1.1's code's shape, which its private named source has too (docs/conversions/PascalCompiler11.md).
    private const string Shape11 = "2225BFA32A61D1E9A5BC3023F9635B5102C633EB7AA30373AB0A6E0DCFB475F7";

    // The SHA-256 of SYSTEM.COMPILER on Apple Pascal 1.1's APPLE2.
    private const string Compiler11Hash = "EC2301A63AC95579DE6A8D4E5568C90D73DE93A81C4814748CC29D519DF7B4ED";

    // 1.0's code's shape, which its private named source has too (docs/conversions/PascalCompiler10.md).
    private const string Shape10 = "F8F1EAFF5E06D0D016582BF9A434443D9139CAEF11C8297A93382A7DAF8AEA91";

    // The SHA-256 of SYSTEM.COMPILER on Apple Pascal 1.0's APPLE2.
    private const string Compiler10Hash = "31BE2CF9866368951AE8A657013067CF2DC1AA507D718D2337B57D30629E0EE3";

    // Apple III Pascal 1.1's code's shape, which its private named source has too but for its call of EXTFILEM's
    // procedure 3 by its new name (docs/conversions/PascalCompilerIII11.md).
    private const string ShapeIII11 = "1640A00A0BB1E12DD865E03482C1E34979E73DF6AC0F4D8515E27C4B6BCA8F5B";

    // The SHA-256 of SYSTEM.COMPILER on Apple III Pascal 1.1's /PASCAL2.
    private const string CompilerIII11Hash = "933DCB185F8CC4FFD523650FCCD9E692129C2801DFAD393B77B7F0A55E014EC0";

    // Apple III Pascal 1.0's code's shape, which its private named source has too
    // (docs/conversions/PascalCompilerIII10.md).
    private const string ShapeIII10 = "34C4D7B79B1F8EA8E6F5A89F841700360B2FECE122244EF21F99740BFC7AB4CA";

    // The SHA-256 of SYSTEM.COMPILER on Apple III Pascal 1.0's /PASCAL2.
    private const string CompilerIII10Hash = "BCC1A7478EE9D21532E4F3911B2928BB6E6E8B89150470E0AB2C6122FC5CEBCF";

    // Apple III Pascal 1.2's code's shape, which its private named source has too but for its calls of DIRSTUFF's and
    // EXTFILEM's procedures and uses of their variables by their new names (docs/conversions/PascalCompilerIII12.md).
    private const string ShapeIII12 = "060828BBA50BEF191C9E14039AFBD76C8930E8B375120071DE8941450526D789";

    // The SHA-256 of SYSTEM.COMPILER on Apple III Pascal 1.2's update disk 2, /UPDATE2.
    private const string CompilerIII12Hash = "81B6A567FC1948FF51EBEBD1121202EA1FEA55CB40FC00E3F7429A11FF3382EC";

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The source's code has the shape of SYSTEM.COMPILER's decompiled source.
    /// </summary>
    [TestMethod]
    public void CompilerKeepsItsCode()
    {
        PascalProgram program = Analyze("1.3");
        program.Includes.Select(include => include.Path).Should().NotContainNulls();
        PascalCodeShape.Digest(program).Should().Be(Shape);
    }

    /// <summary>
    ///  1.2's source's code has the shape of 1.2's SYSTEM.COMPILER's decompiled source.
    /// </summary>
    [TestMethod]
    public void Compiler12KeepsItsCode()
    {
        PascalProgram program = Analyze("1.2");
        program.Includes.Select(include => include.Path).Should().NotContainNulls();
        PascalCodeShape.Digest(program).Should().Be(Shape12);
    }

    /// <summary>
    ///  1.1's source's code has the shape of 1.1's SYSTEM.COMPILER's decompiled source.
    /// </summary>
    [TestMethod]
    public void Compiler11KeepsItsCode()
    {
        PascalProgram program = Analyze("1.1");
        program.Includes.Select(include => include.Path).Should().NotContainNulls();
        PascalCodeShape.Digest(program).Should().Be(Shape11);
    }

    /// <summary>
    ///  1.0's source's code has the shape of 1.0's SYSTEM.COMPILER's decompiled source.
    /// </summary>
    [TestMethod]
    public void Compiler10KeepsItsCode()
    {
        PascalProgram program = Analyze("1.0");
        program.Includes.Select(include => include.Path).Should().NotContainNulls();
        PascalCodeShape.Digest(program).Should().Be(Shape10);
    }

    /// <summary>
    ///  Apple III Pascal 1.1's source's code has the shape of its SYSTEM.COMPILER's decompiled source.
    /// </summary>
    [TestMethod]
    public void CompilerIII11KeepsItsCode()
    {
        PascalProgram program = Analyze("1.1", "apple3");
        program.Includes.Select(include => include.Path).Should().NotContainNulls();
        PascalCodeShape.Digest(program).Should().Be(ShapeIII11);
    }

    /// <summary>
    ///  Apple III Pascal 1.2's source's code has the shape of its SYSTEM.COMPILER's decompiled source.
    /// </summary>
    [TestMethod]
    public void CompilerIII12KeepsItsCode()
    {
        PascalProgram program = Analyze("1.2", "apple3");
        program.Includes.Select(include => include.Path).Should().NotContainNulls();
        PascalCodeShape.Digest(program).Should().Be(ShapeIII12);
    }

    /// <summary>
    ///  Apple III Pascal 1.0's source's code has the shape of its SYSTEM.COMPILER's decompiled source.
    /// </summary>
    [TestMethod]
    public void CompilerIII10KeepsItsCode()
    {
        PascalProgram program = Analyze("1.0", "apple3");
        program.Includes.Select(include => include.Path).Should().NotContainNulls();
        PascalCodeShape.Digest(program).Should().Be(ShapeIII10);
    }

    /// <summary>
    ///  With Apple Pascal 1.3's disks, the source compiles, assembles and links to the same segments as APPLE2's
    ///  SYSTEM.COMPILER.
    /// </summary>
    [TestMethod]
    public void CompilerRebuildsSystemCompiler()
    {
        string apple1 = PascalMediaTests.Apple2Pascal13Disk(1);
        string apple2 = PascalMediaTests.Apple2Pascal13Disk(2);
        string apple3 = PascalMediaTests.Apple2Pascal13Disk(3);
        if (!File.Exists(apple1) || !File.Exists(apple2) || !File.Exists(apple3))
        {
            Assert.Inconclusive("Set RETROCORE_APPLE2_PASCAL_DISKS to a folder with Apple Pascal 1.3's disks.");
        }

        byte[] original = PascalVolume.Read(PascalCompilerRoundTripTests.Sectors(apple2), proDosOrder: false)
            .ReadFile("SYSTEM.COMPILER");

        Convert.ToHexString(SHA256.HashData(original)).Should().Be(CompilerHash);

        (string compiler, _) = Folders("1.3");
        string boot = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}-APPLE1-128K.dsk");
        try
        {
            File.WriteAllBytes(boot, PascalCompilerRoundTripTests.Boot128K(apple1, apple3));
            byte[] compiled = Compile("1.3", boot, apple2);

            string assembly = File.ReadAllText(Path.Join(compiler, "ASSEMBLED.TEXT"));
            (byte[]? assembled, string assembling) = EmulatedPascalTools.Assemble(assembly, apple1, apple2, s_inputs, Apple2Model.IIeEnhanced);
            if (assembled is null) { Assert.Fail($"The Assembler stopped:\n{assembling}"); }

            (byte[]? linked, string linking) = EmulatedPascalTools.Link(compiled, [assembled], apple1, apple2, s_inputs, Apple2Model.IIeEnhanced);
            if (linked is null) { Assert.Fail($"The Linker stopped:\n{linking}"); }

            PascalCodeComparison.Compare(PascalCodeFile.Read(original), PascalCodeFile.Read(linked)).Should().BeEmpty();
        }
        finally
        {
            File.Delete(boot);
        }
    }

    /// <summary>
    ///  With Apple Pascal 1.2's disks, 1.2's source compiles with APPLE2's Compiler to Apple's p-code in every
    ///  procedure, and to its bytes but for one jump table entry of PASCALCO.6, which only the Compiler Apple built
    ///  it with could have written.
    /// </summary>
    [TestMethod]
    public void Compiler12RebuildsSystemCompilerButForOneJumpTableEntry()
    {
        string apple1 = Path.Join(PascalMediaTests.Apple2Disks, "UCSD Pascal 1.2_1.DSK");
        string apple2 = Path.Join(PascalMediaTests.Apple2Disks, "UCSD Pascal 1.2_2.DSK");
        string apple3 = Path.Join(PascalMediaTests.Apple2Disks, "UCSD Pascal 1.2_3.DSK");
        if (!File.Exists(apple1) || !File.Exists(apple2) || !File.Exists(apple3))
        {
            Assert.Inconclusive("Set RETROCORE_APPLE2_PASCAL_DISKS to a folder with Apple Pascal 1.2's disks.");
        }

        byte[] original = PascalVolume.Read(PascalCompilerRoundTripTests.Sectors(apple2), proDosOrder: false)
            .ReadFile("SYSTEM.COMPILER");

        Convert.ToHexString(SHA256.HashData(original)).Should().Be(Compiler12Hash);

        string boot = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}-APPLE1-128K.dsk");
        byte[] compiled;
        try
        {
            File.WriteAllBytes(boot, PascalCompilerRoundTripTests.Boot128K(apple1, apple3));
            compiled = Compile("1.2", boot, apple2);
        }
        finally
        {
            File.Delete(boot);
        }

        PascalCompilerRoundTripTests.RebuildsApple12ButForOneJumpTableEntry(original, compiled);
    }

    /// <summary>
    ///  With Apple Pascal 1.1's APPLE2 and 1.2's disks, 1.1's source compiles with 1.1's Compiler, its segments marked
    ///  version 5 as 1.2's system runs only its own, on 1.2's 128K system, to the same segments as 1.1's
    ///  SYSTEM.COMPILER.
    /// </summary>
    [TestMethod]
    public void Compiler11RebuildsSystemCompiler() =>
        RebuildsWithOwnCompiler("1.1", "UCSD Pascal 1.1_2.dsk", Compiler11Hash);

    /// <summary>
    ///  With Apple Pascal 1.0's APPLE2 and 1.2's disks, 1.0's source compiles with 1.0's Compiler, its segments marked
    ///  version 5 as 1.2's system runs only its own, on 1.2's 128K system, to the same segments as 1.0's
    ///  SYSTEM.COMPILER.
    /// </summary>
    [TestMethod]
    public void Compiler10RebuildsSystemCompiler() =>
        RebuildsWithOwnCompiler("1.0", "UCSD Pascal 1.0_2.DSK", Compiler10Hash);

    /// <summary>
    ///  With Apple III Pascal 1.1's disks, its source compiles with its own Compiler, on an emulated Apple III with the
    ///  files on a ProFile, to the same segments as its SYSTEM.COMPILER. EXTFILEM's interface is compiled first, for
    ///  the source's USES.
    /// </summary>
    [TestMethod]
    public void CompilerIII11RebuildsSystemCompiler()
    {
        string folder = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            (string system, string tools) = Apple3PascalCompilerRoundTripTests.Disks("1.1", folder);
            byte[] original = SosVolume.Read(DiskImageFile.Sectors(tools), proDosOrder: false).ReadFile("SYSTEM.COMPILER");
            Convert.ToHexString(SHA256.HashData(original)).Should().Be(CompilerIII11Hash);

            (string compiler, string globals) = Folders("1.1", "apple3");
            (byte[]? unit, string unitScreen, _, _) = EmulatedApple3PascalTools.Compile(
                File.ReadAllText(Path.Join(globals, "EXTFILEM.TEXT")), system, tools, listing: null, s_inputs);

            if (unit is null) { Assert.Fail($"The Compiler stopped on EXTFILEM:\n{unitScreen}"); }

            Dictionary<string, string> included = [with(StringComparer.OrdinalIgnoreCase)];
            foreach (string file in Directory.EnumerateFiles(compiler, "*.TEXT").Concat(Directory.EnumerateFiles(globals, "*.TEXT")))
            {
                string name = Path.GetFileName(file);
                if (name is not ("COMPILER.TEXT" or "EXTFILEM.TEXT")) { included.TryAdd(name, File.ReadAllText(file)); }
            }

            Dictionary<string, byte[]> units = new() { ["EXTFILEM.CODE"] = unit };
            (byte[]? compiled, string screen) = EmulatedApple3PascalTools.CompileFiles(
                File.ReadAllText(Path.Join(compiler, "COMPILER.TEXT")), included, system, tools, s_inputs, units);

            if (compiled is null) { Assert.Fail($"The Compiler stopped:\n{screen}"); }

            PascalCodeComparison.Compare(PascalCodeFile.Read(original), PascalCodeFile.Read(compiled)).Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple III Pascal 1.2's disks, built from 1.1's and the update's, its source compiles with its own Compiler,
    ///  on an emulated Apple III with the files on a ProFile, to the same segments as its SYSTEM.COMPILER. EXTFILEM's
    ///  and DIRSTUFF's interfaces are compiled first, for the source's USES.
    /// </summary>
    [TestMethod]
    public void CompilerIII12RebuildsSystemCompiler()
    {
        string folder = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            (string system, string tools) = Apple3PascalCompilerRoundTripTests.Disks("1.2", folder);
            byte[] original = SosVolume.Read(DiskImageFile.Sectors(tools), proDosOrder: false).ReadFile("SYSTEM.COMPILER");
            Convert.ToHexString(SHA256.HashData(original)).Should().Be(CompilerIII12Hash);

            (string compiler, string globals) = Folders("1.2", "apple3");
            Dictionary<string, byte[]> units = [];
            foreach (string unit in (ReadOnlySpan<string>)["EXTFILEM", "DIRSTUFF"])
            {
                (byte[]? code, string unitScreen, _, _) = EmulatedApple3PascalTools.Compile(
                    File.ReadAllText(Path.Join(globals, unit + ".TEXT")), system, tools, listing: null, s_inputs);

                if (code is null) { Assert.Fail($"The Compiler stopped on {unit}:\n{unitScreen}"); }

                units[unit + ".CODE"] = code;
            }

            Dictionary<string, string> included = [with(StringComparer.OrdinalIgnoreCase)];
            foreach (string file in Directory.EnumerateFiles(compiler, "*.TEXT").Concat(Directory.EnumerateFiles(globals, "*.TEXT")))
            {
                string name = Path.GetFileName(file);
                if (name is not ("COMPILER.TEXT" or "EXTFILEM.TEXT" or "DIRSTUFF.TEXT"))
                {
                    included.TryAdd(name, File.ReadAllText(file));
                }
            }

            (byte[]? compiled, string screen) = EmulatedApple3PascalTools.CompileFiles(
                File.ReadAllText(Path.Join(compiler, "COMPILER.TEXT")), included, system, tools, s_inputs, units);

            if (compiled is null) { Assert.Fail($"The Compiler stopped:\n{screen}"); }

            PascalCodeComparison.Compare(PascalCodeFile.Read(original), PascalCodeFile.Read(compiled)).Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple III Pascal 1.0's disks, its source compiles with its own Compiler, on an emulated Apple III with the
    ///  files on a ProFile, to the same segments as its SYSTEM.COMPILER. It uses no unit.
    /// </summary>
    [TestMethod]
    public void CompilerIII10RebuildsSystemCompiler()
    {
        string folder = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            (string system, string tools) = Apple3PascalCompilerRoundTripTests.Disks("1.0", folder);
            byte[] original = SosVolume.Read(DiskImageFile.Sectors(tools), proDosOrder: false).ReadFile("SYSTEM.COMPILER");
            Convert.ToHexString(SHA256.HashData(original)).Should().Be(CompilerIII10Hash);

            (string compiler, string globals) = Folders("1.0", "apple3");
            Dictionary<string, string> included = [with(StringComparer.OrdinalIgnoreCase)];
            foreach (string file in Directory.EnumerateFiles(compiler, "*.TEXT").Concat(Directory.EnumerateFiles(globals, "*.TEXT")))
            {
                string name = Path.GetFileName(file);
                if (name is not "COMPILER.TEXT") { included.TryAdd(name, File.ReadAllText(file)); }
            }

            (byte[]? compiled, string screen) = EmulatedApple3PascalTools.CompileFiles(
                File.ReadAllText(Path.Join(compiler, "COMPILER.TEXT")), included, system, tools, s_inputs);

            if (compiled is null) { Assert.Fail($"The Compiler stopped:\n{screen}"); }

            PascalCodeComparison.Compare(PascalCodeFile.Read(original), PascalCodeFile.Read(compiled)).Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // Compiles a version's source with the version's own Compiler, from its APPLE2, on 1.2's 128K system, and checks
    // the result's segments are the Compiler's.
    private static void RebuildsWithOwnCompiler(string version, string disk, string hash)
    {
        string compiler = Path.Join(PascalMediaTests.Apple2Disks, disk);
        string apple1 = Path.Join(PascalMediaTests.Apple2Disks, "UCSD Pascal 1.2_1.DSK");
        string apple2 = Path.Join(PascalMediaTests.Apple2Disks, "UCSD Pascal 1.2_2.DSK");
        string apple3 = Path.Join(PascalMediaTests.Apple2Disks, "UCSD Pascal 1.2_3.DSK");
        if (!File.Exists(compiler) || !File.Exists(apple1) || !File.Exists(apple2) || !File.Exists(apple3))
        {
            Assert.Inconclusive($"Set RETROCORE_APPLE2_PASCAL_DISKS to a folder with Apple Pascal {version}'s and 1.2's disks.");
        }

        byte[] original = PascalVolume.Read(PascalCompilerRoundTripTests.Sectors(compiler), proDosOrder: false)
            .ReadFile("SYSTEM.COMPILER");

        Convert.ToHexString(SHA256.HashData(original)).Should().Be(hash);

        string boot = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}-APPLE1-128K.dsk");
        string tools = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}-APPLE2-{version}.dsk");
        try
        {
            File.WriteAllBytes(boot, PascalCompilerRoundTripTests.Boot128K(apple1, apple3));
            File.WriteAllBytes(tools, PascalCompilerRoundTripTests.ToolsWithCompiler(apple2, original));
            byte[] compiled = Compile(version, boot, tools);
            PascalCodeComparison.Compare(PascalCodeFile.Read(original), PascalCodeFile.Read(compiled)).Should().BeEmpty();
        }
        finally
        {
            File.Delete(boot);
            File.Delete(tools);
        }
    }

    // Compiles a version's source, its main file and the files it includes, on a 128K IIe.
    private static byte[] Compile(string version, string boot, string apple2)
    {
        (string compiler, string system) = Folders(version);
        Dictionary<string, string> included = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string file in Directory.EnumerateFiles(compiler, "*.TEXT").Concat(Directory.EnumerateFiles(system, "*.TEXT")))
        {
            string name = Path.GetFileName(file);
            // The Compiler's folder first, as --includes and the editor look.
            if (name is not ("COMPILER.TEXT" or "ASSEMBLED.TEXT")) { included.TryAdd(name, File.ReadAllText(file)); }
        }

        (byte[]? compiled, string screen) = EmulatedPascalCompiler.CompileFiles(
            File.ReadAllText(Path.Join(compiler, "COMPILER.TEXT")),
            included,
            boot,
            apple2,
            s_inputs,
            Apple2Model.IIeEnhanced);

        return compiled ?? throw new AssertFailedException($"The Compiler stopped:\n{screen}");
    }

    private static PascalProgram Analyze(string version, string machine = "apple2")
    {
        (string compiler, _) = Folders(version, machine);
        string main = Path.Join(compiler, "COMPILER.TEXT");
        return PascalProgram.Analyze(
            main,
            path => File.Exists(path) ? File.ReadAllText(path) : null,
            PascalIncludeFolders.For(main));
    }

    // A version's source's folders in the repository, apple2-1.3 or apple3-1.0.
    private static (string Compiler, string System) Folders(string version, string machine = "apple2")
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !Directory.Exists(Path.Join(root, "src", "Retrocore.Pascal", "Sdk")))
        {
            root = Path.GetDirectoryName(root);
        }

        string sdk = Path.Join(root ?? throw new AssertFailedException("src/Retrocore.Pascal/Sdk is not above the test's folder."), "src", "Retrocore.Pascal", "Sdk");
        return (Path.Join(sdk, "Compiler", $"{machine}-{version}"), Path.Join(sdk, "System", $"{machine}-{version}"));
    }
}
