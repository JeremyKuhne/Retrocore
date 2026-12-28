// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Diagnostics;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Retrocore.Tests;

/// <summary>
///  Resolves and validates external fixture provenance without implicitly downloading data.
/// </summary>
internal static class ExternalTestData
{
    /// <summary>
    ///  The pinned MIT SingleStepTests revision.
    /// </summary>
    internal const string SingleStepPin = "2f6980a2d95757486c7bee24355c360e40e2a224";

    /// <summary>
    ///  The pinned GPL Klaus test-binary revision. No sources or binaries are bundled.
    /// </summary>
    internal const string KlausPin = "7954e2dbb49c469ea286070bf46cdd71aeb29e4b";

    /// <summary>
    ///  The pinned GPL MC6809 functional, cycle, and interrupt test programs.
    /// </summary>
    internal const string M6809Pin = "f445da35665991ec00a7bfc3ab4ce36f4482687e";

    /// <summary>
    ///  Gets the folder that holds every external file the tests read, such as fixtures, ROM dumps and disk images:
    ///  <c>RETROCORE_CACHE</c>, or <c>%USERPROFILE%\Retrocore</c> (<see cref="RetrocorePlaces.Cache"/>).
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is outside AppData because a packaged Windows app, such as the Claude desktop app, sees a private copy of
    ///   AppData: what it or the shells it starts write there is invisible to Explorer, VS Code and other terminals.
    ///  </para>
    /// </remarks>
    internal static string Root => RetrocorePlaces.Current.Cache;

    /// <summary>
    ///  Gets the path of a ROM dump in the folder that a variable names, or without the variable in the external files'.
    ///  Disks and tapes have a library of their own (<see cref="TestMedia"/>).
    /// </summary>
    /// <param name="variable">The variable, such as <c>RETROCORE_KAYPRO</c>. An empty one is not set.</param>
    /// <param name="folder">The external files' folder, such as <c>kaypro</c>.</param>
    /// <param name="file">The dump's path in the folder.</param>
    /// <returns>The full path, where nothing need be.</returns>
    internal static string RomPath(string variable, string folder, string file)
    {
        string? configured = Environment.GetEnvironmentVariable(variable);
        return Path.Join(string.IsNullOrEmpty(configured) ? Path.Join(Root, folder) : configured, file);
    }

    /// <summary>
    ///  Gets MAME's release, such as 289 for 0.289, from the first line of its <c>-version</c>: <c>0.289 (mame0289)</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A version it cannot read counts as a new release, so the test runs. A build from master between releases
    ///   reports the last release, such as <c>0.289 (mame0289-123-gabcdef0)</c>, so it counts as that release even if
    ///   it has later fixes.
    ///  </para>
    /// </remarks>
    /// <param name="mame">MAME's executable.</param>
    /// <returns>The release's number.</returns>
    internal static int MameRelease(string mame)
    {
        ProcessStartInfo start = new(mame, "-version")
        {
            UseShellExecute = false,
            RedirectStandardOutput = true
        };

        using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
        string version = process.StandardOutput.ReadLine() ?? "";
        process.WaitForExit();
        string release = version.Split(' ')[0].Split('.')[^1];
        return int.TryParse(release, NumberStyles.None, CultureInfo.InvariantCulture, out int number) ? number : int.MaxValue;
    }

    /// <summary>
    ///  Gets the external fixture cache.
    /// </summary>
    internal static string Cache => Environment.GetEnvironmentVariable("RETROCORE_TEST_CACHE") ?? DefaultCache;

    /// <summary>
    ///  Gets the default processor fixture cache.
    /// </summary>
    internal static string DefaultCache => Path.Join(Root, "processor-tests");

    /// <summary>
    ///  Loads a fixture after checking its pinned Git blob hash.
    /// </summary>
    /// <param name="pin">The upstream revision.</param>
    /// <param name="relativePath">The manifest's relative path.</param>
    /// <param name="flatten">Whether the binary cache stores only the leaf name.</param>
    /// <returns>The verified fixture bytes.</returns>
    internal static byte[] Read(string pin, string relativePath, bool flatten = false)
    {
        string root = Path.Join(Cache, pin);
        string manifestPath = Path.Join(root, "manifest.json");
        if (!File.Exists(manifestPath))
        {
            Assert.Inconclusive(
                $"External processor fixtures are missing ({manifestPath}). Run tools\\Fetch-ProcessorTests.ps1 with PowerShell 7.");
        }

        using JsonDocument manifest = JsonDocument.Parse(File.ReadAllBytes(manifestPath));
        string? expected = null;
        foreach (JsonElement entry in manifest.RootElement.EnumerateArray())
        {
            if (entry.GetProperty("path").GetString() == relativePath)
            {
                expected = entry.GetProperty("sha").GetString();
                break;
            }
        }

        if (expected is null)
        {
            throw new InvalidDataException($"Fixture missing from pinned manifest: {relativePath}.");
        }

        string local = flatten ? relativePath[(relativePath.LastIndexOf('/') + 1)..] : relativePath.Replace('/', Path.DirectorySeparatorChar);
        return ReadGitBlob(Path.Join(root, local), expected, relativePath);
    }

    /// <summary>
    ///  Reads an external file and checks its Git blob ID, including Git's <c>blob &lt;length&gt;\0</c> header.
    ///  The caller supplies a pin from a known revision; nothing is downloaded.
    /// </summary>
    /// <param name="path">The local file.</param>
    /// <param name="expected">The pinned Git blob ID.</param>
    /// <param name="name">An optional diagnostic name, such as the manifest's relative path.</param>
    /// <returns>The verified bytes.</returns>
    internal static byte[] ReadGitBlob(string path, string expected, string? name = null)
    {
        byte[] bytes = File.ReadAllBytes(path);
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA1);
        hash.AppendData(Encoding.UTF8.GetBytes($"blob {bytes.Length.ToString(CultureInfo.InvariantCulture)}\0"));
        hash.AppendData(bytes);
        string actual = Convert.ToHexString(hash.GetHashAndReset());
        return !actual.Equals(expected, StringComparison.OrdinalIgnoreCase)
            ? throw new InvalidDataException($"Pinned Git blob hash mismatch: {name ?? Path.GetFileName(path)}. Expected {expected}, got {actual}.")
            : bytes;
    }
}
