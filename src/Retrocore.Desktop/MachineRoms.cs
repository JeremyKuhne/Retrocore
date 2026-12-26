// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The machines whose ROM files a folder has, to use in place of the SDK's build.
/// </summary>
internal static class MachineRoms
{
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
}