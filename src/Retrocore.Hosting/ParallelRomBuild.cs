// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.ExceptionServices;

namespace Retrocore.Hosting;

/// <summary>
///  Builds independent ROM sources concurrently without changing image or diagnostic order.
/// </summary>
internal static class ParallelRomBuild
{
    private static readonly ParallelOptions s_options = new()
    {
        MaxDegreeOfParallelism = Math.Min(Environment.ProcessorCount, 8)
    };

    /// <summary>
    ///  Runs the independent builds and rethrows the first failure in source order.
    /// </summary>
    /// <typeparam name="T">The result of one build.</typeparam>
    /// <param name="builds">Builds in their original sequential order.</param>
    /// <returns>The results in the same order.</returns>
    internal static T[] InOrder<T>(params Func<T>[] builds)
    {
        if (builds.Length < 2 || s_options.MaxDegreeOfParallelism == 1)
        {
            return [.. builds.Select(build => build())];
        }

        T[] results = new T[builds.Length];
        ExceptionDispatchInfo?[] errors = new ExceptionDispatchInfo?[builds.Length];
        Parallel.For(0, builds.Length, s_options, i =>
        {
            try
            {
                results[i] = builds[i]();
            }
            catch (Exception error)
            {
                errors[i] = ExceptionDispatchInfo.Capture(error);
            }
        });

        foreach (ExceptionDispatchInfo? failure in errors) { failure?.Throw(); }
        return results;
    }
}
