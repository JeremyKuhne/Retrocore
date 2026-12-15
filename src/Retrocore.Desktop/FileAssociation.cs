// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.Win32;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;

namespace Retrocore.Desktop;

/// <summary>
///  Associates machine files (<c>*.machine.retrocore</c>) with Retrocore Desktop, for the person running it, so
///  opening one from the file explorer opens it here.
/// </summary>
/// <remarks>
///  <para>
///   On Windows the published app registers itself under <c>HKEY_CURRENT_USER\Software\Classes</c> each time it starts,
///   which needs no installer and follows the app when it moves: a <see cref="ProgId"/> whose open command runs it with
///   the file, made the extension's default only when nothing else is, and offered in Open With otherwise. A build run
///   from the source tree (not Native AOT) leaves the association alone, so it does not take the published app's place.
///   Linux's and macOS's associations come with their packages, in the Desktop plan's phase 4.
///  </para>
/// </remarks>
internal static partial class FileAssociation
{
    /// <summary>
    ///  The programmatic identifier machine files are associated with.
    /// </summary>
    internal const string ProgId = "Retrocore.Machine";

    /// <summary>
    ///  The extension the association is for: the shell takes a file's extension from its last dot, so a machine file's
    ///  is <c>.retrocore</c>, which a library's <c>library.retrocore</c> has too; the app says that one is not a machine.
    /// </summary>
    internal const string Extension = ".retrocore";

    private const int AssociationChanged = 0x08000000;

    /// <summary>
    ///  Registers the association for the running app when it is the published one, on Windows; a failure only skips
    ///  it, as the app runs without it.
    /// </summary>
    internal static void RegisterPublished()
    {
        bool published = !System.Runtime.CompilerServices.RuntimeFeature.IsDynamicCodeSupported;
        if (!OperatingSystem.IsWindows() || !published || Environment.ProcessPath is not { } app) { return; }
        try
        {
            using RegistryKey classes = Registry.CurrentUser.CreateSubKey(@"Software\Classes");
            if (Register(classes, app)) { SHChangeNotify(AssociationChanged, 0, 0, 0); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or System.Security.SecurityException)
        {
            // The app runs as well without it.
        }
    }

    /// <summary>
    ///  Registers the association under a classes key, writing only what differs.
    /// </summary>
    /// <param name="classes">The classes key: the user's <c>Software\Classes</c>, or a test's own key.</param>
    /// <param name="app">The app that opens machine files.</param>
    /// <returns>Whether anything was written, which the shell is told of.</returns>
    [SupportedOSPlatform("windows")]
    internal static bool Register(RegistryKey classes, string app)
    {
        bool changed = false;
        using (RegistryKey progId = classes.CreateSubKey(ProgId))
        {
            changed |= Set(progId, "", "Retrocore machine");
            using RegistryKey icon = progId.CreateSubKey("DefaultIcon");
            changed |= Set(icon, "", $"\"{app}\",0");
            using RegistryKey command = progId.CreateSubKey(@"shell\open\command");
            changed |= Set(command, "", $"\"{app}\" \"%1\"");
        }

        using RegistryKey extension = classes.CreateSubKey(Extension);
        if (extension.GetValue("") is not string current || current.Length == 0)
        {
            changed |= Set(extension, "", ProgId);
        }

        using RegistryKey openWith = extension.CreateSubKey("OpenWithProgids");
        if (openWith.GetValue(ProgId) is null)
        {
            openWith.SetValue(ProgId, Array.Empty<byte>(), RegistryValueKind.None);
            changed = true;
        }

        return changed;
    }

    [SupportedOSPlatform("windows")]
    private static bool Set(RegistryKey key, string name, string value)
    {
        if (key.GetValue(name) as string == value) { return false; }
        key.SetValue(name, value);
        return true;
    }

    // Tells the shell associations changed, so the explorer shows the new icon.
    [LibraryImport("shell32.dll")]
    private static partial void SHChangeNotify(int eventId, uint flags, nint item1, nint item2);
}
