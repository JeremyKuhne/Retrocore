// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Imsai;

namespace Retrocore.Hosting;

/// <summary>
///  The IMSAI's firmware as SDK sources: the FIF floppy controller's.
/// </summary>
internal static class ImsaiSdkModules
{
    /// <summary>
    ///  The FIF firmware's source.
    /// </summary>
    internal const string FirmwareSource = "Fifware.asm";

    /// <summary>
    ///  Gets the folder of the sources in the SDK.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Imsai");

    /// <summary>
    ///  Assembles the FIF's firmware.
    /// </summary>
    /// <param name="path">The source, or null for the SDK's.</param>
    /// <returns>The assembly, 2 KB at $0000 of the IFM's memory.</returns>
    /// <exception cref="InvalidDataException">The source has an error.</exception>
    internal static AssemblyResult AssembleFirmware(string? path = null)
    {
        string full = Path.GetFullPath(path ?? Path.Join(RomDirectory, FirmwareSource));
        AssemblyOptions options = new(I8080Isa.Name, origin: 0, ImsaiFloppyController.FirmwareSize)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
