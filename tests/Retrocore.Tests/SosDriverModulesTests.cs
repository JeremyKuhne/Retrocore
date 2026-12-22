// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using Retrocore.Media;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  Verifies that the debugger maps the driver SOS loaded, when several sources and builds are of a device of the same
///  name, on SOS disks built from the SDK's sources.
/// </summary>
[TestClass]
public sealed class SosDriverModulesTests
{
    // The program SOS runs once its drivers are loaded: a jump to itself.
    private const ushort ProgramStart = 0x9000;

    /// <summary>
    ///  The driver SOS loaded is mapped as the release in memory, the device .PRINTER as the serial driver or the
    ///  parallel one, .CONSOLE and .GRAFIX as 1.00 or a later release, and .PROFILE as
    ///  Apple's or the one with a cache, by the code there.
    /// </summary>
    /// <param name="folder">The driver's folder.</param>
    /// <param name="version">The release to build, or 0 for the source's default.</param>
    /// <param name="handler">A routine in it, a name only its source has.</param>
    /// <param name="hasFlag">Whether it has the serial driver 1.30's XMIT flag.</param>
    /// <param name="name">The name the disk gives the device, or empty for the source's.</param>
    [TestMethod]
    [DataRow("Console", 0, "CCNTL18", false, "")]
    [DataRow("Console", 112, "CCNTL18", false, "")]
    [DataRow("Console10", 0, "KIHDONE", false, "")]
    [DataRow("Printer", 0, "ACIAMIH", false, "")]
    [DataRow("Printer", 130, "ACIAMIH", true, "")]
    [DataRow("Printer", 100, "ACIAMIH", false, "")]
    [DataRow("Parallel", 0, "LP_INTR", false, "")]
    [DataRow("Parallel", 0, "LP_INTR", false, ".PARALLEL")]
    [DataRow("Rs232", 0, "RS_IN", false, "")]
    [DataRow("Rs232", 101, "RS_IN", false, "")]
    [DataRow("Tclock", 0, "CLKNIB", false, "")]
    [DataRow("Grafix", 110, "PLOT_RIGHT", false, "")]
    [DataRow("Grafix10", 0, "OTHER_PAGE", false, "")]
    [DataRow("Profile", 0, "INIT_ENT", false, "")]
    [DataRow("ProfileCache", 0, "FIND_CACHED", false, "")]
    [DataRow("Silentype", 100, "MECHBYTE", false, "")]
    public void DriverIsTheOneInMemory(string folder, int version, string handler, bool hasFlag, string name)
    {
        string sdk = SosBootDiskTests.SdkDirectory;
        SosDriver driver = Apple3SdkModules.BuildSosDriver(sdk, folder, version);
        if (name.Length != 0) { driver = Renamed(driver, name); }

        // SOS needs one console driver.
        SosDriver[] drivers = folder.StartsWith("Console", StringComparison.Ordinal)
            ? [driver]
            : [Apple3SdkModules.BuildSosDriver(sdk, "Console"), driver];

        SosVolumeBuilder disk = SosBootDisk.Create(
            "DRIVERS",
            Apple3SdkModules.BuildSosBoot(sdk),
            Apple3SdkModules.BuildSosKernel(sdk),
            SosDriverFile.Write(Apple3SdkModules.BuildSosDriverHeader(sdk, drives: 1), drivers),
            SosInterpreterFile.Write(ProgramStart, [0x4C, (byte)(ProgramStart & 0xFF), ProgramStart >> 8]));

        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3DebugTarget target = new(machine);
        machine.Drives[0].Insert(SectorDiskConverter.Convert(disk.Build(proDosOrder: false), proDosOrder: false), "sdk", "DSK");
        DebugInfo debug = new();
        target.AddSdkModules(debug, sdk);
        MediaRun.Until(target, () => target.ProgramCounter == ProgramStart, 60 * (ulong)target.ClockHertz, "the program");
        target.AddLoadedModules(debug).Should().BeTrue();

        string dib = folder switch
        {
            "Silentype" => "SILENTYPE_DIB",
            "Grafix" or "Grafix10" => "GRAFIX_DIB",
            "Profile" or "ProfileCache" => "DIB_LINK1",
            _ => "IDBLK"
        };

        IDebugModule module = debug.Modules.Single(module => module.TryResolve(handler, out _));
        AssemblyResult source = SosDriverSourceTests.Assemble(folder, version, 0);
        module.TryResolve(handler, out long address).Should().BeTrue();
        module.TryResolve(dib, out long start).Should().BeTrue();
        (address - start).Should().Be(source.SymbolDefinitions.Single(symbol => symbol.Name == handler).Value);
        debug.Modules.Any(module => module.TryResolve("XMIT", out _)).Should().Be(hasFlag);
        if (version != 0)
        {
            module.TryResolve("VERSION", out long mapped).Should().BeTrue();
            mapped.Should().Be(version);
        }
    }

    // A driver whose device has another name, as the System Configuration Program writes it: a length and 15 characters,
    // 4 bytes into the code.
    private static SosDriver Renamed(SosDriver driver, string name)
    {
        byte[] code = [.. driver.Code];
        code[4] = (byte)name.Length;
        Encoding.ASCII.GetBytes(name.PadRight(15)).CopyTo(code, 5);
        return new SosDriver(driver.Comment, code, driver.Relocations);
    }
}
