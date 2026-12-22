// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Verifies that the debugger shows the source of the SOS release in memory, 1.3, 1.1 of either date or 1.0, on
///  SOS disks built from the SDK's sources.
/// </summary>
[TestClass]
public sealed class SosKernelModulesTests
{
    // The program SOS runs once it has started: a jump to itself.
    private const ushort ProgramStart = 0x9000;

    /// <summary>
    ///  Once SOS is in memory, names, positions and SOS's drivers are those of its release. READ is one of the routines
    ///  that are elsewhere in 1.1 and 1.0.
    /// </summary>
    /// <param name="version">The release.</param>
    [TestMethod]
    [DataRow(130)]
    [DataRow(110)]
    [DataRow(109)]
    [DataRow(100)]
    public void KernelIsTheReleaseInMemory(int version)
    {
        string sdk = SosBootDiskTests.SdkDirectory;
        string path = Path.Join(Apple3SdkModules.Directory(sdk), "Sos", "SosKernel.asm");
        AssemblyResult kernel = Apple3SdkModules.AssembleSosKernel(path, version);

        SosVolumeBuilder disk = SosBootDisk.Create(
            "KERNEL",
            Apple3SdkModules.BuildSosBoot(sdk),
            kernel.Sections[0].Bytes.ToArray(),
            Apple3SdkModules.BuildSosDriverFile(sdk, drives: 1, ["Console"]),
            SosInterpreterFile.Write(ProgramStart, [0x4C, (byte)(ProgramStart & 0xFF), ProgramStart >> 8]));

        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3DebugTarget target = new(machine);
        machine.Drives[0].Insert(SectorDiskConverter.Convert(disk.Build(proDosOrder: false), proDosOrder: false), "sdk", "DSK");
        DebugInfo debug = new();
        target.AddSdkModules(debug, sdk);
        target.SosInMemory.Should().Be(0);
        MediaRun.Until(target, () => target.ProgramCounter == ProgramStart, 60 * (ulong)target.ClockHertz, "the program");
        target.AddLoadedModules(debug).Should().BeTrue();
        target.SosInMemory.Should().Be(version);

        int read = (int)kernel.Symbols["BFM::READ"];
        debug.Resolve("BFM::READ").Should().Be(read);
        DebugPosition? position = debug.Position(target, (uint)read);
        position.Should().NotBeNull();
        position.Chain[0].Path.Should().EndWith("ReadWrite.asm");
        debug.Modules.Any(module => module.TryResolve("IDBLK", out _)).Should().BeTrue();

        // The other releases' modules aren't in memory, though much of their code is the same, so their constants name
        // nothing.
        IDebugModule[] kernels = [.. debug.Modules.Where(module => module.TryResolve("BFM::READ", out _))];
        kernels.Select(module => module.InMemory(target)).Should().Equal(true, false, false, false);

        // All the instructions but the few that SOS changes are this release's.
        int held = 0, changed = 0;
        foreach (AssemblySourceMapEntry entry in kernel.SourceMap)
        {
            if (string.IsNullOrEmpty(entry.AddressMode) || entry.Address < 0xBC00) { continue; }
            if (kernels[0].Position(target, (uint)entry.Address) is null) { changed++; } else { held++; }
        }

        held.Should().BeGreaterThan(5000);
        changed.Should().BeLessThan(10);

        // Once the version text is that of a SOS the SDK has no source of, names are 1.3's.
        target.Poke(version == 100 ? 0x1988u : 0x1996u, (byte)'9');
        target.SosInMemory.Should().Be(0);
        target.AddLoadedModules(debug).Should().Be(version != 130);
        int usual = (int)Apple3SdkModules.AssembleSosKernel(path).Symbols["BFM::READ"];
        debug.Resolve("BFM::READ").Should().Be(usual);
    }
}
