// Spreadsheets, presentations and PDF into Word, for the file converter, by
// LibreOffice, if the user has installed it; macOS itself reads none of
// them. It is started only through `Run.swift`, never with the user's own
// file: a copy of it is made in Condu's work folder, LibreOffice writes into
// a folder beside that copy, and it gets a settings folder of its own there,
// so a LibreOffice the user has open is neither touched nor waited for. It
// gets two minutes for a file and is ended when the user stops.
//
// LibreOffice is not installed on the Mac this was written on: the real
// program has not been run. What is proven, with a stand-in that plays
// LibreOffice (`ScriptedRunner`), is Condu's side: the arguments, the copy,
// the settings folder, the time limit and the user's stop, picking up what
// came out, and handing it over.

import ConduCore
import Foundation

enum ConvertOffice {
    /// LibreOffice gets this long for one file.
    static let time: TimeInterval = 120
    /// What the copy of the user's file is called: what comes out is named after it.
    static let copyName = "source"

    /// The format in LibreOffice's own words. For CSV: commas, double quotes,
    /// UTF-8, from the first line, as shown, and a file for every sheet (-1).
    static func filter(_ to: ConvertTo) -> String? {
        switch to {
        case .pdf: return "pdf"
        case .docx: return "docx"
        case .xlsx: return "xlsx"
        case .pptx: return "pptx"
        case .csv: return "csv:Text - txt - csv (StarCalc):44,34,76,1,,0,false,true,false,false,false,-1"
        default: return nil
        }
    }

    /// The ending of what LibreOffice makes for `to`.
    static func ending(_ to: ConvertTo) -> String {
        to == .csv ? "csv" : (filter(to).map { String($0.prefix { $0 != ":" }) } ?? to.ending)
    }

    static func arguments(file: URL, kind: FileKind, filter: String, out: URL, profile: URL) -> [String] {
        var a = ["-env:UserInstallation=" + profile.absoluteString, "--headless", "--norestore", "--nolockcheck"]
        // A PDF is opened as a drawing unless it is told to read the text.
        if kind == .pdf { a.append("--infilter=writer_pdf_import") }
        a += ["--convert-to", filter, "--outdir", out.path, file.path]
        return a
    }

    /// Converts `original` with LibreOffice inside `work`; what came out, in
    /// order, each with the sheet it holds (for CSV) or nil. Throws
    /// `ConvertFailure` or `ConvertStopped`.
    static func make(_ original: URL, kind: FileKind, to: ConvertTo, work: URL, gate: FileGate, runner: Runner,
                     stop: StopFlag) throws -> [(file: URL, sheet: String?)] {
        guard runner.has(.soffice) else { throw ConvertFailure(Tools.Why.needsOffice) }
        guard let filter = filter(to) else { throw ConvertFailure(Tools.Why.notThatFormat) }
        let ext = original.pathExtension.lowercased()
        let copy = work.appendingPathComponent("in", isDirectory: true).appendingPathComponent(copyName + (ext.isEmpty ? "" : "." + ext))
        let out = work.appendingPathComponent("out", isDirectory: true)
        let profile = work.appendingPathComponent("profile", isDirectory: true)
        do {
            try gate.copy(original, to: copy)
            try gate.makeDirectory(out)
            try gate.makeDirectory(profile)
        } catch {
            Log.debug("convert: no room for LibreOffice's work: \(type(of: error))")
            throw ConvertFailure(Tools.Why.noRoom)
        }
        let args = arguments(file: copy, kind: kind, filter: filter, out: out, profile: profile.standardizedFileURL)
        guard let result = runner.run(.soffice, args, in: work, timeout: time, stop: stop) else {
            throw ConvertFailure(Tools.Why.officeFailed)
        }
        switch result.end {
        case .stopped: throw ConvertStopped()
        case .timedOut: throw ConvertFailure(Tools.Why.officeTooLong)
        case .exited:
            if stop.isSet { throw ConvertStopped() }
            // Cut short, what is there may be half a file.
            guard result.status == 0 else {
                Log.debug("convert: LibreOffice gave \(result.status)")
                throw ConvertFailure(Tools.Why.officeFailed)
            }
        }
        let made = cameOut(out, ending: ending(to))
        guard !made.isEmpty else { throw ConvertFailure(Tools.Why.nothingCameOut) }
        return made
    }

    /// The files in `out` with `ending`, by name; a sheet's name is what
    /// LibreOffice put after the copy's name ("source-May.csv").
    static func cameOut(_ out: URL, ending: String) -> [(file: URL, sheet: String?)] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: out.path)) ?? []
        return names.filter { ($0 as NSString).pathExtension.lowercased() == ending && !$0.hasPrefix(".") }.sorted().compactMap { name in
            let file = out.appendingPathComponent(name)
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: file.path, isDirectory: &isFolder), !isFolder.boolValue else { return nil }
            let stem = (name as NSString).deletingPathExtension
            let prefix = copyName + "-"
            return (file, stem.hasPrefix(prefix) ? String(stem.dropFirst(prefix.count)) : nil)
        }
    }
}
