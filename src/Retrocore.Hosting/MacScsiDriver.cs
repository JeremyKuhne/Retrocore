// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Apple's driver for a Macintosh's SCSI hard disks, version 7.3.5, from the SDK's source of it, <c>ScsiDriver.asm</c>.
/// </summary>
internal static class MacScsiDriver
{
    // The driver is all of the assembled bytes, so they are as many as Apple's has.
    private const int Size = 9392;

    /// <summary>
    ///  Assembles the driver.
    /// </summary>
    /// <returns>Its bytes.</returns>
    /// <exception cref="InvalidDataException">The source, which can have been changed, does not assemble.</exception>
    /// <exception cref="IOException">The source is not there.</exception>
    internal static byte[] Assemble()
    {
        string path = Path.GetFullPath(Path.Join(SdkModules.RomDirectory, "Macintosh", "ScsiDriver.asm"));
        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(File.ReadAllText(path), path),
            new AssemblyOptions(M68000Isa.Name, origin: 0, Size)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });

        return result.Success && result.Sections is [{ } section]
            ? section.Bytes.ToArray()
            : throw new InvalidDataException($"The SDK's source of the disk's driver does not assemble: {result.Diagnostics.FirstOrDefault()?.Message}");
    }

    /// <summary>
    ///  Gives a disk that was just made or formatted its driver, when it is a Macintosh's hard disk without one.
    /// </summary>
    /// <param name="image">The disk's image.</param>
    /// <param name="extension">The image's extension.</param>
    /// <returns>The image with the driver, or as it is when it takes none.</returns>
    /// <exception cref="InvalidDataException">The driver's source does not assemble.</exception>
    /// <exception cref="IOException">The driver's source is not there.</exception>
    internal static byte[] Complete(byte[] image, string? extension)
    {
        // Block 0 of a disk with Apple's map starts with ER, and no other new disk's does. A 2MG has a header before it.
        if (!image.AsSpan().StartsWith("ER"u8) && !image.AsSpan().StartsWith("2IMG"u8)) { return image; }
        PartitionedDisk? disk = MediaRecognizer.Read(image, extension)
            .Select(reading => reading.Partitions)
            .FirstOrDefault(disk => disk is not null);

        return disk is { Scheme: PartitionScheme.Apple, EditProblem: null }
            && !disk.Partitions.Any(partition => partition.Role == PartitionRole.Driver)
                ? disk.SetDriver(Assemble())
                : image;
    }
}
