// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Globalization;
using System.Reflection;
using System.Runtime.InteropServices;

namespace Retrocore.Desktop;

/// <summary>
///  Keeps what an unhandled exception says, and its stack, in a file of the <c>Crashes</c> folder of Retrocore's local
///  data. The app still ends, as it would without this.
/// </summary>
internal static class CrashReport
{
    private const int MostKept = 20;

    /// <summary>
    ///  Writes a report of each unhandled exception from now on, and of those in work that nothing waited for, which do
    ///  not end the app.
    /// </summary>
    internal static void Start()
    {
        AppDomain.CurrentDomain.UnhandledException += (_, e) => Report("Retrocore Desktop ended", e.ExceptionObject);
        TaskScheduler.UnobservedTaskException += (_, e) => Report("Work failed that nothing waited for", e.Exception);
    }

    private static void Report(string what, object? exception)
    {
        try
        {
            string path = Write(Path.Join(RetrocorePlaces.Current.LocalData, "Crashes"), what, exception, DateTime.Now);
            Console.Error.WriteLine($"{what}. The report is in {path}");
        }
        catch (Exception failure)
        {
            // The first exception is the one to know of, and the runtime still says it.
            Console.Error.WriteLine($"{what}, and the report could not be written: {failure.Message}");
        }
    }

    /// <summary>
    ///  Writes a report, and deletes the oldest when there are many.
    /// </summary>
    /// <param name="folder">The folder of the reports.</param>
    /// <param name="what">What happened.</param>
    /// <param name="exception">The exception.</param>
    /// <param name="now">When it happened.</param>
    /// <returns>The report's path.</returns>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static string Write(string folder, string what, object? exception, DateTime now)
    {
        Directory.CreateDirectory(folder);
        string name = now.ToString("yyyy-MM-dd HH-mm-ss-fff", CultureInfo.InvariantCulture);
        string path = Path.Join(folder, $"{name}.txt");
        string version = typeof(CrashReport).Assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion ?? "unknown";
        File.WriteAllText(path, $"""
            {what}
            Time:     {now.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture)}
            Version:  {version}
            System:   {RuntimeInformation.OSDescription}, {RuntimeInformation.ProcessArchitecture}
            Runtime:  {RuntimeInformation.FrameworkDescription}

            {exception}

            """);

        // Named by their times, so the oldest are first.
        string[] reports = Directory.GetFiles(folder, "*.txt");
        Array.Sort(reports, StringComparer.Ordinal);
        foreach (string old in reports.SkipLast(MostKept)) { File.Delete(old); }
        return path;
    }
}
