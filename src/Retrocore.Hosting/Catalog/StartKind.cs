// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  What Start Machine starts a machine with, as the extension's run kinds (<c>startFlow.ts</c>) name them.
/// </summary>
internal enum StartKind
{
    /// <summary>
    ///  The machine as it is (<c>machine</c>).
    /// </summary>
    Machine,

    /// <summary>
    ///  A disk image in its first drive (<c>disk</c>).
    /// </summary>
    Disk,

    /// <summary>
    ///  A hard disk image on its hard disk port, which the extension's kinds don't have.
    /// </summary>
    HardDisk,

    /// <summary>
    ///  A tape in its cassette player or Datasette (<c>tape</c>).
    /// </summary>
    Tape,

    /// <summary>
    ///  A cartridge in its slot or expansion port (<c>cartridge</c>).
    /// </summary>
    Cartridge,

    /// <summary>
    ///  An executable, booted from a disk built for it (<c>executable</c>).
    /// </summary>
    Executable,
}
