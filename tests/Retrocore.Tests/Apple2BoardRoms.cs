// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The II's and II Plus's ROMs for the tests that run them: the chip dumps in <c>RETROCORE_II_ROMS</c> and
///  <c>RETROCORE_IIPLUS_ROMS</c> (or <c>apple2-roms</c> under <see cref="ExternalTestData.Root"/>), else the SDK's
///  byte-identical builds (<see cref="SdkModules.BuildRoms"/>).
/// </summary>
internal static class Apple2BoardRoms
{
    private const string IIMonitor = "APPLE II - 341-0004 - INTEGER BASIC MONITOR F800 - 2716.bin";
    private const string IIPlusMonitor = "APPLE II+ - 341-0020 - APPLESOFT BASIC AUTOSTART MONITOR F800 - 2716.bin";

    private static readonly ConcurrentDictionary<(Apple2Model, bool), Apple2Roms> s_sdkRoms = new();
    private static readonly ConcurrentDictionary<Apple2Model, byte[]> s_sdkCards = new();

    /// <summary>
    ///  Gets the folder of the II's chip dumps.
    /// </summary>
    internal static string IIDirectory => Environment.GetEnvironmentVariable("RETROCORE_II_ROMS")
        ?? Path.Join(ExternalTestData.Root, "apple2-roms", "APPLE II");

    /// <summary>
    ///  Gets the folder of the II Plus's chip dumps.
    /// </summary>
    internal static string IIPlusDirectory => Environment.GetEnvironmentVariable("RETROCORE_IIPLUS_ROMS")
        ?? Path.Join(ExternalTestData.Root, "apple2-roms", "APPLE II+");

    /// <summary>
    ///  Gets a model's ROMs: its dumps, or the SDK's build when a chip is missing.
    /// </summary>
    /// <param name="model">The II or the II Plus.</param>
    /// <param name="autostart">For the II, whether its Monitor is the Autostart ROM.</param>
    /// <returns>The ROMs, which nothing writes.</returns>
    internal static Apple2Roms Roms(Apple2Model model, bool autostart = false)
    {
        (string directory, string monitor) = Dumps(model);
        if (File.Exists(Path.Join(directory, monitor)))
        {
            // A chip it needs may be missing, the II Plus's Autostart Monitor for an autostart II among them.
            try { return Apple2Roms.LoadFromDirectory(model, directory, autostart); }
            catch (FileNotFoundException) { }
        }

        return s_sdkRoms.GetOrAdd((model, autostart), static key => SdkModules.BuildRoms(key.Item1, autostart: key.Item2));
    }

    /// <summary>
    ///  Gets a firmware card's 12K, the other model's BASIC and Monitor: its dumps, or the SDK's build when a chip is
    ///  missing.
    /// </summary>
    /// <param name="model">The model whose ROMs the card holds.</param>
    /// <returns>The card's ROM.</returns>
    internal static byte[] FirmwareCard(Apple2Model model)
    {
        (string directory, string monitor) = Dumps(model);
        if (File.Exists(Path.Join(directory, monitor)))
        {
            try { return Apple2Roms.LoadFirmwareCard(model, directory); }
            catch (FileNotFoundException) { }
        }

        return s_sdkCards.GetOrAdd(model, static card => SdkModules.BuildBoardSystem(card, autostart: card == Apple2Model.IIPlus))
            .ToArray();
    }

    private static (string Directory, string Monitor) Dumps(Apple2Model model) => model switch
    {
        Apple2Model.II => (IIDirectory, IIMonitor),
        Apple2Model.IIPlus => (IIPlusDirectory, IIPlusMonitor),
        _ => throw new ArgumentOutOfRangeException(nameof(model), "The board ROMs are the II's or the II Plus's.")
    };
}
