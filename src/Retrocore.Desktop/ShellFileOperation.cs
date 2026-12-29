// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Desktop;

/// <summary>
///  What Windows' <c>SHFileOperationW</c> is to do, its <c>SHFILEOPSTRUCTW</c> as 64-bit Windows lays it out.
/// </summary>
[StructLayout(LayoutKind.Sequential)]
internal unsafe struct ShellFileOperation
{
    /// <summary>
    ///  The window that owns any it shows.
    /// </summary>
    internal nint Window;

    /// <summary>
    ///  What it does.
    /// </summary>
    internal uint Function;

    /// <summary>
    ///  The paths, each ended by a null, and all by another.
    /// </summary>
    internal char* From;

    /// <summary>
    ///  Where they go, when they go somewhere.
    /// </summary>
    internal char* To;

    /// <summary>
    ///  How it goes about it.
    /// </summary>
    internal ushort Flags;

    /// <summary>
    ///  Whether something was left out.
    /// </summary>
    internal int Aborted;

    /// <summary>
    ///  The names it gave, when asked for them.
    /// </summary>
    internal nint Mappings;

    /// <summary>
    ///  The title of its progress window.
    /// </summary>
    internal char* ProgressTitle;
}
