// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace Retrocore.Desktop;

/// <summary>
///  The system's trash: the Recycle Bin on Windows, and the Trash on macOS and on Linux desktops.
/// </summary>
/// <remarks>
///  <para>
///   On Linux it is what the <c>gio</c> program of GLib puts things in, as the desktops' file managers do. Without that
///   program there is none.
///  </para>
/// </remarks>
internal static partial class Trash
{
    // SHFileOperationW's FO_DELETE, and its flags: no progress, no question of its own, the Recycle Bin, no error
    // window, and a warning where there is no bin to put it in, as on a network drive.
    private const uint Delete = 3;
    private const ushort Silent = 0x0004;
    private const ushort NoConfirmation = 0x0010;
    private const ushort AllowUndo = 0x0040;
    private const ushort NoErrorWindow = 0x0400;
    private const ushort WarnIfDestroyed = 0x4000;

    private static readonly string? s_gio = OperatingSystem.IsLinux() ? FindGio() : null;

    /// <summary>
    ///  Gets whether there is one.
    /// </summary>
    internal static bool IsSupported => OperatingSystem.IsWindows() || OperatingSystem.IsMacOS() || s_gio is not null;

    /// <summary>
    ///  Gets what the system calls it, for a sentence.
    /// </summary>
    internal static string Name => OperatingSystem.IsWindows() ? "the Recycle Bin" : "the Trash";

    /// <summary>
    ///  Puts a file, or a folder with all it holds, in the trash.
    /// </summary>
    /// <param name="path">Its full path.</param>
    /// <exception cref="IOException">It is not put there.</exception>
    /// <exception cref="PlatformNotSupportedException">There is none here.</exception>
    internal static void Put(string path) => Put([path]);

    /// <summary>
    ///  Puts files, or folders with all they hold, in the trash.
    /// </summary>
    /// <param name="paths">Their full paths.</param>
    /// <exception cref="IOException">One of them is not put there. Others may be.</exception>
    /// <exception cref="PlatformNotSupportedException">There is none here.</exception>
    internal static void Put(IReadOnlyList<string> paths)
    {
        if (paths.Count == 0) { return; }
        if (OperatingSystem.IsWindows()) { Recycle(paths); }
        else if (OperatingSystem.IsMacOS()) { MacTrash.Put(paths); }
        else if (s_gio is { } gio) { RunGio(gio, paths); }
        else { throw new PlatformNotSupportedException(); }
    }

    private static string? FindGio() => (Environment.GetEnvironmentVariable("PATH") ?? "")
        .Split(Path.PathSeparator, StringSplitOptions.RemoveEmptyEntries)
        .Select(folder => Path.Join(folder, "gio"))
        .FirstOrDefault(File.Exists);

    private static void RunGio(string gio, IReadOnlyList<string> paths)
    {
        try
        {
            ProcessStartInfo start = new(gio, ["trash", "--", .. paths]) { RedirectStandardError = true };
            using Process process = Process.Start(start) ?? throw new IOException($"{gio} did not start.");
            string said = process.StandardError.ReadToEnd().Trim();
            process.WaitForExit();
            if (process.ExitCode != 0)
            {
                throw new IOException(said.Length != 0 ? said : $"{paths[0]} could not be put in the Trash.");
            }
        }
        catch (Win32Exception exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    private static unsafe void Recycle(IReadOnlyList<string> paths)
    {
        string path = paths[0];

        // A list of paths, each ended by a null, which a second null ends.
        fixed (char* from = $"{string.Join('\0', paths)}\0\0")
        {
            ShellFileOperation operation = new()
            {
                Function = Delete, From = from, Flags = Silent | NoConfirmation | AllowUndo | NoErrorWindow | WarnIfDestroyed
            };

            int result = SHFileOperationW(&operation);
            if (result != 0 || operation.Aborted != 0)
            {
                throw new IOException(result != 0 ? $"{path} could not be deleted (error {result})." : $"{path} was not deleted.");
            }
        }
    }

    [LibraryImport("shell32.dll")]
    private static unsafe partial int SHFileOperationW(ShellFileOperation* operation);
}
