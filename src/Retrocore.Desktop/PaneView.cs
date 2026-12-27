// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The views the side pane shows, one at a time, each with its icon in the activity bar.
/// </summary>
internal enum PaneView
{
    /// <summary>
    ///  The Machine Library: New Machine, Open Machine File, and the recent, starred and saved machines.
    /// </summary>
    Library,

    /// <summary>
    ///  The machine shown: its hardware, drives, display and sound.
    /// </summary>
    Machine,

    /// <summary>
    ///  One of the machine's drives: the disk or tape in it, and what else can go in.
    /// </summary>
    Drive,

    /// <summary>
    ///  The app's settings.
    /// </summary>
    Settings,
}
