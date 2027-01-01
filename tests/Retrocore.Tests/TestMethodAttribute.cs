// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  MSTest's attribute for a test, whose place this takes in these tests by its name. When <c>sdk/RomSources.props</c> has a
///  ROM as <c>symbols</c> and the repository has none of its source, or the environment variable <c>RetrocoreRomSource</c>
///  is <c>symbols</c>, a test that fails for want of a ROM's source is inconclusive, as one without its disk is.
///  Otherwise it fails, as the source should be there.
/// </summary>
/// <param name="path">The test's file.</param>
/// <param name="line">The test's line.</param>
[AttributeUsage(AttributeTargets.Method)]
internal sealed partial class TestMethodAttribute([CallerFilePath] string path = "", [CallerLineNumber] int line = -1)
    : Microsoft.VisualStudio.TestTools.UnitTesting.TestMethodAttribute(path, line)
{
    private static readonly bool s_lacksAll = Environment.GetEnvironmentVariable("RetrocoreRomSource") == "symbols";
    private static readonly Lazy<bool> s_lacksSources = new(() => s_lacksAll || RomSourceListTests.LacksSources());

    /// <inheritdoc/>
    public override async Task<TestResult[]> ExecuteAsync(ITestMethod testMethod)
    {
        TestResult[] results = await base.ExecuteAsync(testMethod);
        foreach (TestResult result in results.Where(result => result.Outcome == UnitTestOutcome.Failed && s_lacksSources.Value))
        {
            // One of a source that the repository has is a real failure.
            if (MissingSource(result.TestFailureException) is { } missing && (s_lacksAll || !RomSourceListTests.HasNamed(missing)))
            {
                result.Outcome = UnitTestOutcome.Inconclusive;
                result.TestFailureException = new AssertInconclusiveException($"A ROM's source is left out: {missing}");
            }
        }

        return results;
    }

    /// <summary>
    ///  Finds what a failure says of a ROM's source that isn't there.
    /// </summary>
    /// <param name="exception">The failure, whose message can quote another's.</param>
    /// <returns>What it says, or null when the failure is about something else.</returns>
    internal static string? MissingSource(Exception? exception) =>
        exception is not null && Missing().Match(exception.ToString()) is { Success: true } match ? match.Value : null;

    // How the hosts, the assembler and .NET say it.
    [GeneratedRegex("""has no source (to build|of it)[^\n]*|The SDK('s archive)? has no [^\n]*|it boots its (DOS 3\.3|SOS) disk, but [^\n]*|The SDK's [^\n]* is missing[^\n]*|The [^\n]* is missing (a ROM|\d+ ROMs)\.|Could not find (file|a part of the path) '[^'\n]*[/\\](Inputs|Sdk|Roms)[/\\][^'\n]*'|Include source '[^'\n]*' was not found""")]
    private static partial Regex Missing();
}
