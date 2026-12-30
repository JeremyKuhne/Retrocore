// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Diagnostics;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  Measures how long a machine takes to build without the window, and how much of that its ROMs take.
/// </summary>
internal static class RomReport
{
    /// <summary>
    ///  Builds the machine once, as a launch does, and writes the times and the ROMs' digest to the console.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>0.</returns>
    internal static int Run(CatalogMachine machine)
    {
        JsonObject configuration = MachineCatalog.Configuration(machine);
        RomBuildTimes.Start();
        long started = Stopwatch.GetTimestamp();
        IDebugTarget target = OffMachine.Build(configuration);
        TimeSpan elapsed = Stopwatch.GetElapsedTime(started);
        (target as IDisposable)?.Dispose();
        Console.Out.WriteLine(FormattableString.Invariant($"machine ms: {elapsed.TotalMilliseconds:0.00}"));
        Console.Out.WriteLine(RomBuildTimes.Describe());
        Console.Out.WriteLine($"rom images: {RomBuildTimes.Digest()}");
        return 0;
    }
}
