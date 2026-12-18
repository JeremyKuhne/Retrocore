// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Pascal;

namespace Retrocore.Tests;

/// <summary>
///  Apple III Pascal with a ProFile in slot 4: its system disk's driver file, and a source of several files compiled
///  from the ProFile.
/// </summary>
/// <remarks>
///  <para>
///   Apple III Pascal's disks are in <c>RETROCORE_APPLE3_DISKS</c>; 1.2's are built from 1.1's and the update's, as for
///   <see cref="Apple3PascalTests"/>.
///  </para>
/// </remarks>
[TestClass]
public class Apple3PascalProFileTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    private const string Main = """
        PROGRAM SPIKE;
        VAR I: INTEGER;
        (*$I PART.TEXT*)
        BEGIN
          SHOW(3)
        END.
        """;

    private const string Part = """
        PROCEDURE SHOW(N: INTEGER);
        BEGIN
          FOR I := 1 TO N DO WRITELN('LINE ', I)
        END;
        """;

    private const string Whole = """
        PROGRAM SPIKE;
        VAR I: INTEGER;
        PROCEDURE SHOW(N: INTEGER);
        BEGIN
          FOR I := 1 TO N DO WRITELN('LINE ', I)
        END;
        BEGIN
          SHOW(3)
        END.
        """;

    /// <summary>
    ///  The system disk's <c>SOS.DRIVER</c> trades <c>.SILENTYPE</c> for the SDK's <c>.PROFILE</c>, keeping its other
    ///  drivers in order, its header, its boot blocks and every other file.
    /// </summary>
    /// <param name="version">Apple III Pascal's version: 1.0 or 1.1; 1.2's /PASCAL1 has 1.1's.</param>
    [TestMethod]
    [DataRow("1.0")]
    [DataRow("1.1")]
    public void SystemDiskTradesSilentypeForProFile(string version)
    {
        (string system, _) = Apple3PascalCompilerRoundTripTests.Disks(version, Path.GetTempPath());
        byte[] image = File.ReadAllBytes(system);
        SosVolume original = SosVolume.Read(image, proDosOrder: false);
        SosVolume rebuilt = SosVolume.Read(EmulatedApple3PascalSystem.WithProFileDriver(image, s_inputs), proDosOrder: false);

        rebuilt.Name.Should().Be(original.Name);
        rebuilt.Block(0).Should().Equal(original.Block(0));
        rebuilt.Block(1).Should().Equal(original.Block(1));
        rebuilt.Files.Select(file => (file.Name, file.FileType)).Should().Equal(original.Files.Select(file => (file.Name, file.FileType)));
        foreach (SosFileEntry file in original.Files.Where(file => file.Name != "SOS.DRIVER"))
        {
            rebuilt.ReadFile(file.Name).Should().Equal(original.ReadFile(file.Name), file.Name);
        }

        SosDriverFile before = SosDriverFile.Read(original.ReadFile("SOS.DRIVER"));
        SosDriverFile after = SosDriverFile.Read(rebuilt.ReadFile("SOS.DRIVER"));
        after.Header.ToArray().Should().Equal(before.Header.ToArray());
        before.Drivers.Select(Name).Should().Contain(".SILENTYPE");
        after.Drivers.Select(Name).Should().Equal([.. before.Drivers.Select(Name).Where(name => name != ".SILENTYPE"), ".PROFILE"]);
        after.Drivers[^1].Code.Should().Equal(Apple3SdkModules.BuildSosDriver(s_inputs, "Profile").Code);

        // A disk without .SILENTYPE has no room made for .PROFILE.
        Action again = () => EmulatedApple3PascalSystem.WithProFileDriver(EmulatedApple3PascalSystem.WithProFileDriver(image, s_inputs), s_inputs);
        again.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A program whose procedure is in a file it includes compiles from the ProFile to the same segments as the program
    ///  written as one file.
    /// </summary>
    /// <param name="version">Apple III Pascal's version: 1.0, 1.1 or 1.2.</param>
    [TestMethod]
    [DataRow("1.0")]
    [DataRow("1.1")]
    [DataRow("1.2")]
    public void IncludesCompileFromTheProFile(string version)
    {
        string folder = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            (string system, string tools) = Apple3PascalCompilerRoundTripTests.Disks(version, folder);
            (byte[]? whole, string wholeScreen, _, _) = EmulatedApple3PascalTools.Compile(Whole, system, tools, listing: null, s_inputs);
            if (whole is null) { Assert.Fail($"The Compiler stopped on the one file:\n{wholeScreen}"); }

            Dictionary<string, string> included = new() { ["part.text"] = Part };
            (byte[]? parts, string partsScreen) = EmulatedApple3PascalTools.CompileFiles(Main, included, system, tools, s_inputs);
            if (parts is null) { Assert.Fail($"The Compiler stopped on the included file:\n{partsScreen}"); }

            PascalCodeComparison.Compare(PascalCodeFile.Read(whole), PascalCodeFile.Read(parts)).Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program that uses a unit, named by <c>$U</c> without a volume, and includes a file compiles from the ProFile,
    ///  the unit's code beside it, to the same segments as the program written as one file. 1.0's Filer cannot set the
    ///  prefix that finds the unit.
    /// </summary>
    /// <param name="version">Apple III Pascal's version: 1.1 or 1.2.</param>
    [TestMethod]
    [DataRow("1.1")]
    [DataRow("1.2")]
    public void UnitsCompileFromTheProFile(string version)
    {
        const string Unit = """
            UNIT U;
            INTERFACE
            PROCEDURE HI;
            IMPLEMENTATION
            PROCEDURE HI;
            BEGIN WRITELN('HI') END;
            END.
            """;

        string folder = Path.Join(Path.GetTempPath(), $"Retrocore-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            (string system, string tools) = Apple3PascalCompilerRoundTripTests.Disks(version, folder);
            (byte[]? unit, string unitScreen, _, _) = EmulatedApple3PascalTools.Compile(Unit, system, tools, listing: null, s_inputs);
            if (unit is null) { Assert.Fail($"The Compiler stopped on the unit:\n{unitScreen}"); }

            Dictionary<string, byte[]> units = new() { ["U.CODE"] = unit };
            (byte[]? whole, string wholeScreen, _, _) = EmulatedApple3PascalTools.Compile(
                "PROGRAM P;\nUSES (*$U U.CODE*) U;\nPROCEDURE SHOW;\nBEGIN HI END;\nBEGIN SHOW END.", system, tools, listing: null, s_inputs, units);

            if (whole is null) { Assert.Fail($"The Compiler stopped on the one file:\n{wholeScreen}"); }

            Dictionary<string, string> included = new() { ["PART.TEXT"] = "PROCEDURE SHOW;\nBEGIN HI END;" };
            (byte[]? parts, string partsScreen) = EmulatedApple3PascalTools.CompileFiles(
                "PROGRAM P;\nUSES (*$U U.CODE*) U;\n(*$I PART.TEXT*)\nBEGIN SHOW END.", included, system, tools, s_inputs, units);

            if (parts is null) { Assert.Fail($"The Compiler stopped on the included file:\n{partsScreen}"); }

            PascalCodeComparison.Compare(PascalCodeFile.Read(whole), PascalCodeFile.Read(parts)).Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A file the main file includes but is not given, or one /WORK cannot hold by its name, is refused before the
    ///  system starts.
    /// </summary>
    [TestMethod]
    public void MissingIncludeIsRefused()
    {
        Action compile = () => EmulatedApple3PascalTools.CompileFiles(Main, new Dictionary<string, string>(), "PASCAL1.dsk", "PASCAL2.dsk");
        compile.Should().Throw<IOException>().WithMessage("*PART.TEXT*");

        // The main file is SOURCE.TEXT on /WORK, so no included file can be.
        Dictionary<string, string> clash = new() { ["PART.TEXT"] = Part, ["SOURCE.TEXT"] = Part };
        Action named = () => EmulatedApple3PascalTools.CompileFiles(Main, clash, "PASCAL1.dsk", "PASCAL2.dsk");
        named.Should().Throw<IOException>().WithInnerException<ArgumentException>();
    }

    // A driver's device name, from its first DIB: the link and entry words, then the name's length and letters.
    private static string Name(SosDriver driver) => System.Text.Encoding.ASCII.GetString(driver.Code, 5, driver.Code[4]);
}
