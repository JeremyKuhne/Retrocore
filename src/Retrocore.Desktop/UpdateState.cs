// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What the app knows of a newer version of itself.
/// </summary>
internal enum UpdateState
{
    /// <summary>
    ///  This copy was unpacked or built, not installed, so it can't replace itself.
    /// </summary>
    NotInstalled,

    /// <summary>
    ///  It never looked, or found a newer version before the app started and has not looked since.
    /// </summary>
    Unchecked,

    /// <summary>
    ///  Looking for a newer version.
    /// </summary>
    Checking,

    /// <summary>
    ///  The last look, which the person asked for, failed.
    /// </summary>
    CheckFailed,

    /// <summary>
    ///  There is no newer version.
    /// </summary>
    Latest,

    /// <summary>
    ///  There is a newer version to download.
    /// </summary>
    Available,

    /// <summary>
    ///  The newer version is being downloaded.
    /// </summary>
    Downloading,

    /// <summary>
    ///  The newer version could not be downloaded.
    /// </summary>
    DownloadFailed,

    /// <summary>
    ///  The newer version is here, and is installed when the person restarts the app for it.
    /// </summary>
    Ready
}
