// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a row of a startup script does, in the editor of how a release starts.
/// </summary>
internal enum StartupRowKind
{
    /// <summary>
    ///  Waits until the machine is ready for a command.
    /// </summary>
    Prompt,

    /// <summary>
    ///  Waits until the screen shows a text.
    /// </summary>
    Screen,

    /// <summary>
    ///  Waits a number of seconds.
    /// </summary>
    Seconds,

    /// <summary>
    ///  Types a line, with Enter after it.
    /// </summary>
    Line,

    /// <summary>
    ///  Types keys as they are.
    /// </summary>
    Keys
}
