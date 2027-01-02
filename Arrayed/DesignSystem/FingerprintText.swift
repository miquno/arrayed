import SwiftUI
import UnraidAPI

/// A certificate fingerprint in short groups, so that it can be compared line by line.
struct FingerprintText: View {
    private let groups: [String]

    init(_ fingerprint: CertificateFingerprint) {
        let bytes = fingerprint.text.split(separator: ":")
        groups = stride(from: 0, to: bytes.count, by: 4).map { start in
            bytes[start..<min(start + 4, bytes.count)].joined(separator: " ")
        }
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            lines(groupsPerLine: 2)
            lines(groupsPerLine: 1)
        }
        .font(.callout.monospaced())
        .accessibilityElement(children: .combine)
    }

    private func lines(groupsPerLine count: Int) -> some View {
        VStack(alignment: .leading) {
            ForEach(Array(stride(from: 0, to: groups.count, by: count)), id: \.self) { start in
                Text(verbatim: groups[start..<min(start + count, groups.count)].joined(separator: "  "))
                    .fixedSize()
            }
        }
    }
}
