// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Unbroken.LaunchBox.Plugins;
using Unbroken.LaunchBox.Plugins.Data;

namespace Retrocore.LaunchBox;

/// <summary>
///  The item in LaunchBox's Tools menu that adds Retrocore to its emulators, or fills in what is missing there.
/// </summary>
public sealed class RetrocoreMenuItem : ISystemMenuItemPlugin
{
    private const string Name = "Retrocore";

    /// <inheritdoc/>
    public string Caption => "Set Up Retrocore...";

    /// <inheritdoc/>
    public Image? IconImage => null;

    /// <inheritdoc/>
    public bool ShowInLaunchBox => true;

    /// <inheritdoc/>
    public bool ShowInBigBox => false;

    /// <inheritdoc/>
    public bool AllowInBigBoxWhenLocked => false;

    /// <inheritdoc/>
    public void OnSelected()
    {
        try
        {
            IDataManager data = PluginHelper.DataManager ?? throw new InvalidOperationException("LaunchBox gave it no data.");
            IEmulator? before = LaunchBoxEmulator.Find(data);

            string? program = null;
            if (before is null || !File.Exists(Path.GetFullPath(before.ApplicationPath, Root())))
            {
                program = PickProgram();
                if (program is null) { return; }
            }

            int added = LaunchBoxEmulator.Set(data, program);
            string platforms = added switch
            {
                0 => "",
                1 => " It was added to 1 platform.",
                _ => $" It was added to {added} platforms.",
            };

            MessageBox.Show(
                $"Retrocore is {(before is null ? "one of LaunchBox's emulators now" : "set up in LaunchBox")}.{platforms}\n\n"
                    + "Platforms that have another default emulator start their games in that one. To change that, open Retrocore in "
                    + "Manage Emulators and check Default Emulator beside the platform.",
                Name,
                MessageBoxButtons.OK,
                MessageBoxIcon.Information);
        }
        catch (Exception exception)
        {
            // LaunchBox's data can fail in ways that it doesn't say, and none of them is to end LaunchBox.
            MessageBox.Show($"Retrocore could not be set up: {exception.Message}", Name, MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }

    // LaunchBox's folder, which paths in its data start from: the one that has the Plugins folder this is in.
    private static string Root()
    {
        string file = typeof(RetrocoreMenuItem).Assembly.Location;
        for (string? folder = Path.GetDirectoryName(file); folder is not null; folder = Path.GetDirectoryName(folder))
        {
            if (Path.GetFileName(folder).Equals("Plugins", StringComparison.OrdinalIgnoreCase))
            {
                return Path.GetDirectoryName(folder) ?? folder;
            }
        }

        return AppContext.BaseDirectory;
    }

    private static string? PickProgram()
    {
        using OpenFileDialog dialog = new()
        {
            Title = "Where is Retrocore Desktop?",
            Filter = $"Retrocore Desktop|{LaunchBoxEmulator.Program}",
            CheckFileExists = true,
        };

        if (dialog.ShowDialog() != DialogResult.OK) { return null; }

        // Any file's name can be typed, and the scripts look for this program.
        string name = Path.GetFileName(dialog.FileName);
        return name.Equals(LaunchBoxEmulator.Program, StringComparison.OrdinalIgnoreCase)
            ? dialog.FileName
            : throw new InvalidOperationException($"{name} isn't {LaunchBoxEmulator.Program}.");
    }
}
