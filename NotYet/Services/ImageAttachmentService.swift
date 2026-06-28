import Foundation
import UIKit

struct ImageAttachmentService {
    private let directoryName = "PurchaseImages"

    func saveImages(_ imageData: [Data], for itemID: UUID) throws -> [String] {
        var fileNames: [String] = []

        for data in imageData {
            fileNames.append(try saveImageData(data, for: itemID))
        }

        return fileNames
    }

    func saveImageData(_ data: Data, for itemID: UUID) throws -> String {
        let fileName = "\(itemID.uuidString)-\(UUID().uuidString).img"
        try data.write(to: try imageURL(named: fileName), options: .atomic)
        return fileName
    }

    func image(named fileName: String) -> UIImage? {
        guard let data = try? Data(contentsOf: imageURLIfPresent(named: fileName)) else {
            return nil
        }

        return UIImage(data: data)
    }

    func deleteImages(named fileNames: [String]) {
        for fileName in fileNames {
            try? FileManager.default.removeItem(at: imageURLIfPresent(named: fileName))
        }
    }

    private func imageURL(named fileName: String) throws -> URL {
        let directory = try imageDirectory()
        return directory.appendingPathComponent(fileName)
    }

    private func imageURLIfPresent(named fileName: String) -> URL {
        let directory = (try? imageDirectory()) ?? FileManager.default.temporaryDirectory
        return directory.appendingPathComponent(fileName)
    }

    private func imageDirectory() throws -> URL {
        let baseDirectory = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = baseDirectory.appendingPathComponent(directoryName, isDirectory: true)

        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        return directory
    }
}
