// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Unbroken.LaunchBox.Plugins.Data;

namespace Retrocore.LaunchBox;

/// <summary>
///  Retrocore Desktop among LaunchBox's emulators.
/// </summary>
/// <remarks>
///  <para>
///   What a person changed there stays: only what is empty is filled in, and only platforms that are not there are added.
///  </para>
/// </remarks>
internal static class LaunchBoxEmulator
{
    /// <summary>
    ///  The name of Retrocore Desktop's program.
    /// </summary>
    internal const string Program = "retrocore-desktop.exe";

    private const string Title = "Retrocore";
    private const string Options = "--launcher --fullscreen";

    // The window closes as by its close button, which saves the game's disks. LaunchBox may otherwise end the process.
    private const string Exit = $"WinClose, ahk_exe {Program}";
    private const string NextDisk = $"WinActivate, ahk_exe {Program}\r\nSend, ^+d";

    /// <summary>
    ///  Gets LaunchBox's platforms, by the names in its games database, and the machines that each one's games start in:
    ///  the one that a game's file is for, or else the first.
    /// </summary>
    internal static IReadOnlyList<(string Platform, string Models)> Platforms { get; } =
    [
        ("Amstrad CPC", "cpc6128,cpc464"),
        ("Apple II", "apple2-iie-enhanced"),
        ("Apple IIGS", "apple2gs"),
        ("Apple Mac OS", "macplus,macsefdhd"),
        ("Atari 800", "atari800xl"),
        ("Atari ST", "atarist"),
        ("BBC Microcomputer System", "bbcb"),
        ("Coleco ADAM", "adam"),
        ("ColecoVision", "colecovision"),
        ("Commodore 128", "c128"),
        ("Commodore 64", "c64"),
        ("Commodore PET", "pet4032,pet2001"),
        ("Commodore VIC-20", "vic20"),
        ("Dragon 32/64", "dragon32,dragon64"),
        ("Jupiter Ace", "jupiterace"),
        ("Microsoft MSX", "msx"),
        ("Microsoft MSX2", "nms8250"),
        ("Microsoft MSX2+", "fsa1wx"),
        ("Sinclair ZX Spectrum", "spectrum,spectrum128,spectrumplus3"),
        ("Sinclair ZX-81", "zx81"),
        ("TRS-80 Color Computer", "coco2"),
        ("Tandy TRS-80", "trs80-model1-level2,trs80-model3"),
        ("Texas Instruments TI 99/4A", "ti99-4a"),
    ];

    /// <summary>
    ///  Finds Retrocore among the emulators, by its program's name.
    /// </summary>
    /// <param name="data">LaunchBox's data.</param>
    /// <returns>It, or null when it isn't there.</returns>
    internal static IEmulator? Find(IDataManager data) => data.GetAllEmulators().FirstOrDefault(IsRetrocore);

    /// <summary>
    ///  Adds Retrocore to the emulators, or fills in what is missing there, and saves LaunchBox's data.
    /// </summary>
    /// <param name="data">LaunchBox's data.</param>
    /// <param name="program">
    ///  The full path of Retrocore Desktop's program, or null to leave the one that is there.
    /// </param>
    /// <returns>How many platforms it was added to.</returns>
    /// <exception cref="ArgumentNullException">It isn't there, and no program was given.</exception>
    internal static int Set(IDataManager data, string? program)
    {
        IEmulator? emulator = Find(data);
        if (emulator is null) { ArgumentNullException.ThrowIfNull(program); }

        // Another emulator that starts a platform's games stays the one that does, until the person chooses.
        string? id = emulator?.Id;
        IEnumerable<string> others = data.GetAllEmulators()
            .Where(other => other.Id != id)
            .SelectMany(other => other.GetAllEmulatorPlatforms() ?? [])
            .Select(each => each.Platform);

        HashSet<string> taken = new(others, StringComparer.OrdinalIgnoreCase);
        if (emulator is null)
        {
            emulator = data.AddNewEmulator();
            emulator.Title = Title;

            // What LaunchBox gives a new emulator isn't the person's.
            emulator.CommandLine = Options;
            emulator.ExitAutoHotkeyScript = Exit;
            emulator.SwapDiscsAutoHotkeyScript = NextDisk;
        }

        if (program is not null) { emulator.ApplicationPath = program; }
        if (string.IsNullOrWhiteSpace(emulator.CommandLine)) { emulator.CommandLine = Options; }
        if (string.IsNullOrWhiteSpace(emulator.ExitAutoHotkeyScript))
        {
            emulator.ExitAutoHotkeyScript = Exit;
        }

        if (string.IsNullOrWhiteSpace(emulator.SwapDiscsAutoHotkeyScript))
        {
            emulator.SwapDiscsAutoHotkeyScript = NextDisk;
        }

        IEnumerable<string> names = (emulator.GetAllEmulatorPlatforms() ?? []).Select(each => each.Platform);
        HashSet<string> present = new(names, StringComparer.OrdinalIgnoreCase);
        int added = 0;
        foreach ((string name, string models) in Platforms)
        {
            if (present.Contains(name)) { continue; }
            IEmulatorPlatform platform = emulator.AddNewEmulatorPlatform();
            platform.Platform = name;
            platform.CommandLine = $"{Options} --model {models}";
            platform.M3uDiscLoadEnabled = true;
            platform.IsDefault = !taken.Contains(name);
            added++;
        }

        data.Save(wait: true);
        return added;
    }

    private static bool IsRetrocore(IEmulator emulator) =>
        string.Equals(emulator.ApplicationPath?.Split('\\', '/')[^1], Program, StringComparison.OrdinalIgnoreCase);
}
