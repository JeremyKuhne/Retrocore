// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Runtime.Versioning;

namespace Retrocore.Desktop;

/// <summary>
///  The app's bundle on macOS, a folder whose signature no longer holds once anything in it changes.
/// </summary>
internal static partial class MacApp
{
    private const string ObjectiveC = "/usr/lib/libobjc.A.dylib";
    private const string CoreVideo = "/System/Library/Frameworks/CoreVideo.framework/CoreVideo";

    /// <summary>
    ///  Gets whether a program is in an app's bundle.
    /// </summary>
    /// <param name="program">The program's folder.</param>
    /// <returns>Whether it is where a bundle has its program.</returns>
    internal static bool Has(string program) =>
        Path.TrimEndingDirectorySeparator(program).EndsWith(".app/Contents/MacOS", StringComparison.Ordinal);

    /// <summary>
    ///  Keeps macOS from handing over the files named on the command line as if they were opened from the Finder too, as
    ///  the app opens those itself. It holds for this run only, and is for before the app's windows start.
    /// </summary>
    [SupportedOSPlatform("macos")]
    internal static void KeepArguments()
    {
        nint name = Send(Class("NSString"), Selector("stringWithUTF8String:"), "NSTreatUnknownArgumentsAsOpen");
        nint no = Send(Class("NSNumber"), Selector("numberWithInt:"), 0);
        nint defaults = Send(Class("NSDictionary"), Selector("dictionaryWithObject:forKey:"), no, name);
        Send(Send(Class("NSUserDefaults"), Selector("standardUserDefaults")), Selector("registerDefaults:"), defaults);
    }

    /// <summary>
    ///  Gets whether a display is awake. Avalonia paces its frames by a display link, and ends the app as it starts when
    ///  macOS has none to give, as while every display is asleep.
    /// </summary>
    /// <returns>Whether macOS gives a display link.</returns>
    [SupportedOSPlatform("macos")]
    internal static bool HasDisplay()
    {
        if (CreateDisplayLink(out nint link) != 0) { return false; }
        ReleaseDisplayLink(link);
        return true;
    }

    /// <summary>
    ///  Waits until a display is awake.
    /// </summary>
    /// <param name="hasDisplay">Whether one is.</param>
    /// <param name="sleeping">What to do once, when none is at first.</param>
    /// <param name="pause">Waits before asking again.</param>
    internal static void WaitForDisplay(Func<bool> hasDisplay, Action sleeping, Action pause)
    {
        if (hasDisplay()) { return; }
        sleeping();
        do { pause(); }
        while (!hasDisplay());
    }

    /// <summary>
    ///  Gets what to say of a file that could not be opened. macOS asks once whether the app may open files in a folder
    ///  such as Documents, and a file there is refused from then on when the answer was no.
    /// </summary>
    /// <param name="exception">Why it could not be.</param>
    /// <returns>Its message, and where that answer can be changed when access was refused.</returns>
    internal static string WithPrivacyHint(Exception exception) =>
        exception is UnauthorizedAccessException || exception.InnerException is UnauthorizedAccessException
            ? $"{exception.Message} If macOS keeps Retrocore out of that folder, allow it in System Settings, Privacy & Security, Files & Folders, and open the machine again."
            : exception.Message;

    [LibraryImport(CoreVideo, EntryPoint = "CVDisplayLinkCreateWithActiveCGDisplays")]
    private static partial int CreateDisplayLink(out nint link);

    [LibraryImport(CoreVideo, EntryPoint = "CVDisplayLinkRelease")]
    private static partial void ReleaseDisplayLink(nint link);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_getClass", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Class(string name);

    [LibraryImport(ObjectiveC, EntryPoint = "sel_registerName", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Selector(string name);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Send(nint receiver, nint selector, string argument);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector, nint argument);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector, nint first, nint second);
}
