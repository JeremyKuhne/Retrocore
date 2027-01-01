// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;

namespace Retrocore.Hosting;

// The 810s' and 1050s' 6507s, each a processor of its own beside the computer's 6502.
internal sealed partial class AtariDebugTarget
{
    private AtariDriveDebugProcessor[]? _driveProcessors;
    private IReadOnlyList<IDebugProcessor>? _processors;
    private IReadOnlyList<DebugMemoryBank>? _banks;

    /// <summary>
    ///  Gets the 6507s of the drives that run their firmware: none for drives emulated at the command level.
    /// </summary>
    internal IReadOnlyList<AtariDriveDebugProcessor> DriveProcessors => _driveProcessors ??=
        [.. _machine.Drives.OfType<IAtariDriveProcessor>().Select(drive => new AtariDriveDebugProcessor(this, drive))];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 6502, then each of the <see cref="DriveProcessors"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors => _processors ??= [this, .. DriveProcessors];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each drive's address space, named as its view's bank is, such as <c>drive1:0x0180</c>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks => _banks ??= [.. DriveProcessors.Select(view => view.Bank)];

    // The drives' firmware's source, for each drive, where the SDK has the revision they have. They all have the same.
    private void AddDriveFirmware(DebugInfo debug, string sdk)
    {
        if (_machine.Drives.OfType<IAtariDriveProcessor>().FirstOrDefault() is not { } drive) { return; }
        (string Source, int Origin, int Version) build = drive switch
        {
            Atari810 { Revision: 'B' } => ("Atari810.asm", AtariSdkModules.DriveOrigin, 2),
            Atari810 { Revision: 'C' } => ("Atari810.asm", AtariSdkModules.DriveOrigin, 3),
            Atari1050 { Revision: 'H' or 'J' or 'K' or 'L' } atari1050 =>
                ("Atari1050.asm", AtariSdkModules.Drive1050Origin, atari1050.Revision - 'A' + 1),
            Atari810 => Users("Atari810.asm", AtariSdkModules.DriveOrigin, 3, 2),
            Atari1050 => Users("Atari1050.asm", AtariSdkModules.Drive1050Origin, 12, 11, 10, 8),
            _ => default
        };

        if (build.Source is null
            || FindSource(
                debug,
                sdk,
                build.Source,
                drive.Firmware,
                build.Origin,
                build.Version,
                DriveProcessors[0].Area).Shown is not { } firmware)
        {
            return;
        }

        foreach (AtariDriveDebugProcessor view in DriveProcessors)
        {
            debug.Add(new SourceMapModule(firmware, view.Area));
        }

        // A revision that Retrocore doesn't know can be what a source of the user's own builds.
        (string Source, int Origin, int Version) Users(string source, int origin, params int[] versions) =>
            AtariSdkModules.UsersVersion(sdk, source, drive.Firmware, origin, versions) is { } version
                ? (source, origin, version)
                : default;
    }
}
