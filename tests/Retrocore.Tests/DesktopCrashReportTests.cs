// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  The reports that Retrocore Desktop leaves of its crashes.
/// </summary>
[TestClass]
public sealed class DesktopCrashReportTests
{
    /// <summary>
    ///  A report has what happened and the exceptions with their stacks, and only the newest reports are kept.
    /// </summary>
    [TestMethod]
    public void TheNewestReportsAreKept()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-crashes-{Guid.NewGuid():N}");
        try
        {
            DateTime start = new(2026, 12, 28, 23, 59, 50);
            for (int second = 0; second < 25; second++)
            {
                CrashReport.Write(folder, "It ended", Thrown(), start.AddSeconds(second));
            }

            string[] reports = [.. Directory.GetFiles(folder).Order(StringComparer.Ordinal)];
            reports.Should().HaveCount(20);
            Path.GetFileName(reports[0]).Should().Be("2026-12-28 23-59-55-000.txt");
            Path.GetFileName(reports[^1]).Should().Be("2026-12-29 00-00-14-000.txt");
            File.ReadAllText(reports[^1]).Should()
                .StartWith("It ended").And.Contain("2026-12-29 00:00:14")
                .And.Contain("The outer one").And.Contain("The inner one").And.Contain(nameof(Thrown));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static InvalidOperationException Thrown()
    {
        try
        {
            throw new InvalidOperationException("The outer one", new IOException("The inner one"));
        }
        catch (InvalidOperationException exception)
        {
            return exception;
        }
    }
}
