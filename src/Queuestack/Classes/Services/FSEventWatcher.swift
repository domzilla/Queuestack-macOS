//
//  FSEventWatcher.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import CoreServices
import DZFoundation
import Foundation

/// Watches a directory tree for changes using FSEvents
@MainActor
final class FSEventWatcher {
    enum Change {
        /// Item files were added, changed or removed
        case items(paths: [String])
        /// Directories were moved or removed, which isn't reported for the files inside
        case directories
    }

    private var stream: FSEventStreamRef?
    private var watchedPath = ""
    /// FSEvents reports paths with symlinks resolved
    private var resolvedPath = ""
    private var onChange: ((Change) -> Void)?

    private let latency: CFTimeInterval = 0.3

    isolated deinit {
        self.stop()
    }

    func start(path: URL, onChange: @escaping (Change) -> Void) {
        self.stop()

        self.watchedPath = path.path
        self.resolvedPath = realpath(path.path, nil).map { resolved in
            defer { free(resolved) }
            return String(cString: resolved)
        } ?? path.path
        self.onChange = onChange

        var context = FSEventStreamContext()
        context.info = Unmanaged.passUnretained(self).toOpaque()

        let flags = UInt32(
            kFSEventStreamCreateFlagUseCFTypes |
                kFSEventStreamCreateFlagFileEvents |
                kFSEventStreamCreateFlagNoDefer
        )

        guard
            let stream = FSEventStreamCreate(
                kCFAllocatorDefault,
                Self.eventCallback,
                &context,
                [path.path] as CFArray,
                FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
                self.latency,
                flags
            ) else
        {
            DZLog("Failed to create FSEvent stream for \(path.path)")
            return
        }

        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
        DZLog("Started watching: \(path.path)")
    }

    func stop() {
        guard let stream = self.stream else { return }

        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
        self.onChange = nil
        DZLog("Stopped watching: \(self.watchedPath)")
    }

    // MARK: - FSEvents Callback

    /// The stream is scheduled on the main queue
    private nonisolated static let eventCallback: FSEventStreamCallback = { _, info, count, eventPaths, eventFlags, _ in
        guard
            let info,
            let paths = unsafeBitCast(eventPaths, to: NSArray.self) as? [String] else { return }
        let flags = Array(UnsafeBufferPointer(start: eventFlags, count: count))

        let watcher = Unmanaged<FSEventWatcher>.fromOpaque(info).takeUnretainedValue()

        MainActor.assumeIsolated {
            watcher.handleEvents(paths: paths, flags: flags)
        }
    }

    private func handleEvents(paths: [String], flags: [FSEventStreamEventFlags]) {
        var itemPaths: [String] = []

        for (path, flags) in zip(paths, flags) {
            if self.isDirectoryChange(path: path, flags: flags) {
                self.onChange?(.directories)
                return
            }
            if CLIConstants.FileConventions.isItemFile(path) {
                itemPaths.append(self.watchedPath + path.dropFirst(self.resolvedPath.count))
            }
        }

        if !itemPaths.isEmpty {
            self.onChange?(.items(paths: itemPaths))
        }
    }

    private func isDirectoryChange(path: String, flags: FSEventStreamEventFlags) -> Bool {
        let flags = Int(flags)
        if flags & kFSEventStreamEventFlagMustScanSubDirs != 0 {
            return true
        }
        return flags & kFSEventStreamEventFlagItemIsDir != 0
            && flags & (kFSEventStreamEventFlagItemRenamed | kFSEventStreamEventFlagItemRemoved) != 0
            && !CLIConstants.FileConventions.isInsideAttachmentDirectory(path)
    }
}
