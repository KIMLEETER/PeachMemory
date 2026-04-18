import SwiftUI

enum AnswerDiff {
    static func submittedAttributedString(submitted: String, expected: String) -> AttributedString {
        attributedString(
            for: submitted,
            comparedWith: expected,
            highlightFill: Color.red.opacity(0.16),
            highlightText: PeachTheme.danger,
            fallback: "미입력"
        )
    }

    static func expectedAttributedString(submitted: String, expected: String) -> AttributedString {
        attributedString(
            for: expected,
            comparedWith: submitted,
            highlightFill: Color.green.opacity(0.16),
            highlightText: PeachTheme.success,
            fallback: "정답 없음"
        )
    }

    private static func attributedString(
        for base: String,
        comparedWith other: String,
        highlightFill: Color,
        highlightText: Color,
        fallback: String
    ) -> AttributedString {
        let usesWordUnits = base.contains(where: \.isWhitespace) || other.contains(where: \.isWhitespace)
        let baseUnits = units(for: base, useWords: usesWordUnits)
        let otherUnits = units(for: other, useWords: usesWordUnits)

        guard !baseUnits.isEmpty else {
            return AttributedString(fallback)
        }

        let matchedIndices = lcsIndices(lhs: baseUnits, rhs: otherUnits).lhs
        let separator = usesWordUnits ? " " : ""
        var result = AttributedString()

        for index in baseUnits.indices {
            var piece = AttributedString(baseUnits[index])
            if matchedIndices.contains(index) {
                piece.foregroundColor = PeachTheme.text
            } else {
                piece.foregroundColor = highlightText
                piece.backgroundColor = highlightFill
            }
            result += piece

            if index < baseUnits.count - 1 {
                result += AttributedString(separator)
            }
        }

        return result
    }

    private static func units(for text: String, useWords: Bool) -> [String] {
        if useWords {
            return text
                .split(whereSeparator: \.isWhitespace)
                .map(String.init)
        }

        return Array(text).map(String.init)
    }

    private static func lcsIndices(lhs: [String], rhs: [String]) -> (lhs: Set<Int>, rhs: Set<Int>) {
        guard !lhs.isEmpty, !rhs.isEmpty else {
            return ([], [])
        }

        var table = Array(
            repeating: Array(repeating: 0, count: rhs.count + 1),
            count: lhs.count + 1
        )

        for leftIndex in lhs.indices {
            for rightIndex in rhs.indices {
                if lhs[leftIndex] == rhs[rightIndex] {
                    table[leftIndex + 1][rightIndex + 1] = table[leftIndex][rightIndex] + 1
                } else {
                    table[leftIndex + 1][rightIndex + 1] = max(
                        table[leftIndex][rightIndex + 1],
                        table[leftIndex + 1][rightIndex]
                    )
                }
            }
        }

        var leftMatches: Set<Int> = []
        var rightMatches: Set<Int> = []
        var left = lhs.count
        var right = rhs.count

        while left > 0, right > 0 {
            if lhs[left - 1] == rhs[right - 1] {
                leftMatches.insert(left - 1)
                rightMatches.insert(right - 1)
                left -= 1
                right -= 1
            } else if table[left - 1][right] >= table[left][right - 1] {
                left -= 1
            } else {
                right -= 1
            }
        }

        return (leftMatches, rightMatches)
    }
}
