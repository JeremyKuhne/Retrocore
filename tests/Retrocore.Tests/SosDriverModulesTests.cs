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
    ///  The device .PRINTER is the serial driver, of either release, or the parallel one, by the code in memory.
    /// </summary>
    /// <param name="folder">The driver's folder.</param>
    /// <param name="define">The symbol that chooses its build, or empty.</param>
    /// <param name="handler">Its interrupt handler, a name only its source has.</param>
    /// <param name="hasFlag">Whether it has the serial driver 1.30's XMIT flag.</param>
    /// <param name="name">The name the disk gives the device, or empty for the source's.</param>
    [TestMethod]
    [DataRow("Printer", "", "ACIAMIH", false, "")]
    [DataRow("Printer", "RELEASE_130", "ACIAMIH", true, "")]
    [DataRow("Parallel", "", "LP_INTR", false, "")]
    [DataRow("Parallel", "", "LP_INTR", false, ".PARALLEL")]
    public void PrinterIsTheDriverInMemory(string folder, string define, string handler, bool hasFlag, string name)
    {
        string sdk = SosBootDiskTests.SdkDirectory;
        SosDriver console = Apple3SdkModules.BuildSosDriver(sdk, "Console");
        SosDriver printer = Apple3SdkModules.BuildSosDriver(sdk, folder, define);
        if (name.Length != 0) { printer = Renamed(printer, name); }
        SosVolumeBuilder disk = SosBootDisk.Create(
            "DRIVERS",
            Apple3SdkModules.BuildSosBoot(sdk),
            Apple3SdkModules.BuildSosKernel(sdk),
            SosDriverFile.Write(Apple3SdkModules.BuildSosDriverHeader(sdk, drives: 1), [console, printer]),
            SosInterpreterFile.Write(ProgramStart, [0x4C, (byte)(ProgramStart & 0xFF), ProgramStart >> 8]));

        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3DebugTarget target = new(machine);
        machine.Drives[0].Insert(SectorDiskConverter.Convert(disk.Build(proDosOrder: false), proDosOrder: false), "sdk", "DSK");
        DebugInfo debug = new();
        target.AddSdkModules(debug, sdk);
        MediaRun.Until(target, () => target.ProgramCounter == ProgramStart, 60 * (ulong)target.ClockHertz, "the program");
        target.AddLoadedModules(debug).Should().BeTrue();

        IDebugModule module = debug.Modules.Single(module => module.TryResolve(handler, out _));
        AssemblyResult source = SosDriverSourceTests.Assemble(folder, define, 0);
        module.TryResolve(handler, out long address).Should().BeTrue();
        module.TryResolve("IDBLK", out long start).Should().BeTrue();
        (address - start).Should().Be(source.SymbolDefinitions.Single(symbol => symbol.Name == handler).Value);
        debug.Modules.Any(module => module.TryResolve("XMIT", out _)).Should().Be(hasFlag);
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
