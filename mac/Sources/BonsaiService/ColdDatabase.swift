import Foundation
import GRDB
import SQLite3

/// Read a checkpointed WAL database without creating sidecars on the source volume.
enum ColdDatabase {
  enum Failure: Error { case unavailable }

  private static func fileState(_ path: String) throws -> stat? {
    var info = stat()
    if lstat(path, &info) == 0 {
      guard info.st_mode & S_IFMT == S_IFREG else { throw Failure.unavailable }
      return info
    }
    guard errno == ENOENT else { throw Failure.unavailable }
    return nil
  }

  private static func hasWAL(_ path: String) throws -> Bool {
    let wal = try fileState(path + "-wal") != nil
    let shared = try fileState(path + "-shm") != nil
    guard wal == shared else { throw Failure.unavailable }
    return wal
  }

  private static func unchanged(_ path: String, _ original: stat) throws {
    guard let current = try fileState(path), current.st_dev == original.st_dev,
      current.st_ino == original.st_ino, current.st_size == original.st_size,
      current.st_mtimespec.tv_sec == original.st_mtimespec.tv_sec,
      current.st_mtimespec.tv_nsec == original.st_mtimespec.tv_nsec,
      current.st_ctimespec.tv_sec == original.st_ctimespec.tv_sec,
      current.st_ctimespec.tv_nsec == original.st_ctimespec.tv_nsec,
      try !hasWAL(path), try fileState(path + "-journal") == nil
    else { throw Failure.unavailable }
  }

  /// A nil result selects the usual live SQLite read transaction.
  static func readIfClosed<T>(_ path: String, _ body: (Database) throws -> T) throws -> T? {
    if try hasWAL(path) { return nil }
    guard let original = try fileState(path) else { throw Failure.unavailable }
    let file = try FileHandle(forReadingFrom: URL(fileURLWithPath: path))
    defer { try? file.close() }
    var opened = stat()
    guard fstat(file.fileDescriptor, &opened) == 0, opened.st_dev == original.st_dev,
      opened.st_ino == original.st_ino
    else { throw Failure.unavailable }
    guard let header = try file.read(upToCount: 20), header.count == 20,
      header[18] == 2, header[19] == 2
    else { return nil }
    guard (100...67_108_864).contains(original.st_size) else { throw Failure.unavailable }
    try unchanged(path, original)
    let queue = try DatabaseQueue()
    defer { try? queue.close() }
    let result = try queue.writeWithoutTransaction { database in
      try load(file.fileDescriptor, size: Int(original.st_size), into: database)
      try unchanged(path, original)
      try database.execute(sql: "PRAGMA query_only=ON; PRAGMA temp_store=MEMORY")
      return try body(database)
    }
    try unchanged(path, original)
    return result
  }

  private static func load(_ descriptor: Int32, size: Int, into database: Database) throws {
    guard let allocation = sqlite3_malloc64(UInt64(size)) else { throw Failure.unavailable }
    let bytes = allocation.assumingMemoryBound(to: UInt8.self)
    guard pread(descriptor, bytes, size, 0) == size, bytes[18] == 2, bytes[19] == 2 else {
      sqlite3_free(allocation)
      throw Failure.unavailable
    }
    // sqlite3_deserialize needs rollback format on the detached memory image.
    // FREEONCLOSE hands allocation ownership to SQLite even on failure.
    bytes[18] = 1
    bytes[19] = 1
    let flags = UInt32(SQLITE_DESERIALIZE_READONLY | SQLITE_DESERIALIZE_FREEONCLOSE)
    guard
      sqlite3_deserialize(
        database.sqliteConnection, "main", bytes, Int64(size), Int64(size), flags) == SQLITE_OK
    else { throw Failure.unavailable }
  }
}
