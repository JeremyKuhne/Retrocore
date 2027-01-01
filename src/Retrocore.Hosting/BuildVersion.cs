// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;

namespace Retrocore.Hosting;

/// <summary>
///  What a program of Retrocore's says its version is. Written out it is <c>0.1.0 (90dfa60)</c>.
/// </summary>
/// <param name="Number">The version, such as <c>0.1.0</c> or <c>0.1.0-preview.12</c>.</param>
/// <param name="Commit">The start of the commit it was built from, or null when the build didn't know it.</param>
internal sealed record BuildVersion(string Number, string? Commit)
{
    private const int CommitLength = 7;

    /// <summary>
    ///  Reads the version built into an assembly.
    /// </summary>
    /// <param name="assembly">The assembly.</param>
    /// <returns>Its version.</returns>
    internal static BuildVersion Of(Assembly assembly) =>
        Parse(assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion ?? "0.0.0");

    /// <summary>
    ///  Reads an informational version, in which the SDK puts the commit after a plus sign.
    /// </summary>
    /// <param name="text">The version, such as <c>0.1.0+90dfa60…</c>.</param>
    /// <returns>Its parts.</returns>
    internal static BuildVersion Parse(string text)
    {
        int plus = text.IndexOf('+', StringComparison.Ordinal);
        if (plus < 0) { return new(text, Commit: null); }

        string commit = text[(plus + 1)..];
        return new(text[..plus], commit.Length == 0 ? null : commit[..Math.Min(CommitLength, commit.Length)]);
    }

    /// <inheritdoc/>
    public override string ToString() => Commit is null ? Number : $"{Number} ({Commit})";
}
