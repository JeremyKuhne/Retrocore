// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A check the tour makes that failed.
/// </summary>
internal sealed class TourCheckException : Exception
{
    /// <summary>
    ///  Creates the exception.
    /// </summary>
    public TourCheckException()
    {
    }

    /// <summary>
    ///  Creates the exception with what was expected.
    /// </summary>
    /// <param name="message">What was expected.</param>
    public TourCheckException(string message) : base(message)
    {
    }

    /// <summary>
    ///  Creates the exception with what was expected and the exception behind it.
    /// </summary>
    /// <param name="message">What was expected.</param>
    /// <param name="innerException">The exception behind it.</param>
    public TourCheckException(string message, Exception innerException) : base(message, innerException)
    {
    }
}
