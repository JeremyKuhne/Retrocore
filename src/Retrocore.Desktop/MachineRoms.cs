// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The machines whose ROM files a folder has, to use in place of the SDK's build.
/// </summary>
internal static class MachineRoms
{
    // A full path that has no file, before the extension, by which some machines choose the drive or card.
    private static readonly string s_nowhere = Path.Join(Path.GetTempPath(), $"retrocore-no-image-{Guid.NewGuid():N}");

    /// <summary>
    ///  Gets the machines that would run on a folder's ROM files.
    /// </summary>
    /// <param name="folder">The folder to look in.</param>
    /// <returns>The machines, each of which has the ROMs there that it must have to use the folder.</returns>
    internal static IReadOnlyList<CatalogMachine> In(string folder) =>
    [
        .. MachineCatalog.Machines.Where(machine => LaunchRoms.Holds(
            MachineCatalog.Configuration(machine),
            folder,
            args => (OffMachine.Build(args) as IDisposable)?.Dispose())),
    ];

    /// <summary>
    ///  Gets a start's machine as it is without the start's images.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Most machines keep the drives or cards that the images go in, empty. The CoCo's disk controller is fitted only for
    ///   a disk, so it is left out, and a dump of its ROM that cannot be read is not noticed. The Adam has only the drives
    ///   whose ROMs its folder has, and refuses an image for another only as it starts, so a folder with part of its set
    ///   is not noticed either.
    ///  </para>
    /// </remarks>
    /// <param name="start">The start.</param>
    /// <returns>Its launch configuration, the same for every start that needs the same ROMs.</returns>
    internal static JsonObject Bare(LibraryStart start)
    {
        JsonObject bare = (JsonObject)start.Configuration.DeepClone();
        bare.Remove("name");
        bare.Remove(StartupScript.Option);

        // A launch makes a ProFile that is not there.
        bare.Remove("profile");
        LaunchMedia.ChangePaths(bare, path => s_nowhere + PackedImage.KindOf(path));
        return MachineCatalog.WithoutGoneMedia(bare, []);
    }

    /// <summary>
    ///  Gets whether a machine has the ROMs it needs: its own dumps, or the SDK's build. It builds the machine, so not on
    ///  the UI thread.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration, as <see cref="Bare"/> gives it.</param>
    /// <param name="folders">The folders the user keeps ROM files in.</param>
    /// <returns>Whether it has.</returns>
    internal static bool Has(JsonObject configuration, IReadOnlyList<string> folders)
    {
        JsonObject asked = (JsonObject)configuration.DeepClone();
        LaunchRoms.WithFolders(asked, folders);
        try
        {
            (OffMachine.Build(asked) as IDisposable)?.Dispose();
            return true;
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or InvalidOperationException or IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }
}
