import Foundation
import PDFKit
import UIKit
import UniformTypeIdentifiers

/// Turns an imported file into plain text.
/// Supports .txt, .md, .rtf and .pdf. (For .docx, export to PDF or RTF from Word/Pages first.)
enum ManuscriptImporter {
    static let supportedTypes: [UTType] = [.plainText, .text, .rtf, .pdf,
                                           UTType(filenameExtension: "md") ?? .plainText]

    enum ImportError: LocalizedError {
        case unreadable, empty
        var errorDescription: String? {
            switch self {
            case .unreadable: "That file couldn't be read. Try exporting it as PDF, RTF or plain text."
            case .empty: "No text was found in that file. If it's a scanned PDF, it needs OCR first."
            }
        }
    }

    static func extractText(from url: URL) throws -> String {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let type = UTType(filenameExtension: url.pathExtension) ?? .plainText
        let text: String

        if type.conforms(to: .pdf) {
            guard let doc = PDFDocument(url: url) else { throw ImportError.unreadable }
            text = (0..<doc.pageCount)
                .compactMap { doc.page(at: $0)?.string }
                .joined(separator: "\n\n")
        } else if type.conforms(to: .rtf) {
            let data = try Data(contentsOf: url)
            let attributed = try NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil)
            text = attributed.string
        } else {
            if let s = try? String(contentsOf: url, encoding: .utf8) {
                text = s
            } else if let s = try? String(contentsOf: url, encoding: .isoLatin1) {
                text = s
            } else {
                throw ImportError.unreadable
            }
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ImportError.empty }
        return trimmed
    }
}
