// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  Finds the characters of the machine that an image is for.
/// </summary>
internal static class ImageCharacters
{
    /// <summary>
    ///  Finds them: those of the machine shown when its drives take such an image, or else of the likeliest.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="session">The machine shown, and where its ROMs are.</param>
    /// <returns>The characters, or null when there are none.</returns>
    internal static Task<MachineCharacters?> Of(MediaImage image, MachineSession session)
    {
        CatalogMachine? shown = session.CatalogMachine;
        IReadOnlyList<string> folders = [.. session.RomFolders];

        // The first time a machine is built for them, which takes a moment.
        return Task.Run(() =>
        {
            CatalogMachine? machine = shown;
            if (image.Path is { } path)
            {
                IReadOnlyList<StartFileChoice> choices = StartFile.Choices(path);
                if (shown is null || !choices.Any(choice => choice.Machine == shown))
                {
                    machine = Best(path) ?? (choices.Count != 0 ? choices[0].Machine : null);
                }
            }

            // A file has the codes that a Commodore prints, and not those that its screen keeps.
            MachineCharacters? read = machine is null ? null : MachineCharacters.Of(machine, folders);
            return image.Volumes.Any(volume => FilePreview.IsCommodore(volume.FileSystem)) ? read?.InPetscii : read;
        });
    }

    // The file can be gone while the image is still open.
    private static CatalogMachine? Best(string path)
    {
        try
        {
            return StartFile.Best(path)?.Machine;
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return null;
        }
    }
}
