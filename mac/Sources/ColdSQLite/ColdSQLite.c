#include "ColdSQLite.h"
#include <pthread.h>
#include <stddef.h>

// A page-at-a-time view of a checkpointed database. Keep SQLite's Unix
// descriptor and shared locking. Never open a journal, map the file, or
// assume immutability. Swift rejects racing changes around the transaction.
typedef struct {
    sqlite3_file file;
    int remaining;
    sqlite3_file underlying; // SQLite allocates its full szOsFile here.
} ColdFile;

static sqlite3_file *source(sqlite3_file *file) {
    return &((ColdFile *)file)->underlying;
}

static int closeFile(sqlite3_file *file) {
    sqlite3_file *f = source(file);
    return f->pMethods->xClose(f);
}

static int readPage(sqlite3_file *file, void *buffer, int length, sqlite3_int64 offset) {
    ColdFile *cold = (ColdFile *)file;
    if (length < 0 || offset < 0 || length > cold->remaining) return SQLITE_IOERR_READ;
    cold->remaining -= length;
    sqlite3_file *f = source(file);
    int rc = f->pMethods->xRead(f, buffer, length, offset);
    if (rc != SQLITE_OK) return rc;

    // As in the smaller detached image, translate WAL format only in
    // SQLite's read buffer. Handle partial header reads too.
    unsigned char *bytes = buffer;
    for (int i = 18; i <= 19; i++) {
        if (offset <= i && i - offset < length && bytes[i - offset] == 2)
            bytes[i - offset] = 1;
    }
    return SQLITE_OK;
}

static int fileSize(sqlite3_file *file, sqlite3_int64 *size) {
    sqlite3_file *f = source(file);
    return f->pMethods->xFileSize(f, size);
}

static int lockFile(sqlite3_file *file, int level) {
    sqlite3_file *f = source(file);
    if (level > SQLITE_LOCK_SHARED) return SQLITE_READONLY;
    return f->pMethods->xLock(f, level);
}

static int unlockFile(sqlite3_file *file, int level) {
    sqlite3_file *f = source(file);
    return f->pMethods->xUnlock(f, level);
}

static int reserved(sqlite3_file *file, int *result) {
    sqlite3_file *f = source(file);
    return f->pMethods->xCheckReservedLock(f, result);
}

static int denyWrite(sqlite3_file *f, const void *b, int n, sqlite3_int64 off) { return SQLITE_READONLY; }
static int denyTruncate(sqlite3_file *f, sqlite3_int64 size) { return SQLITE_READONLY; }
static int denySync(sqlite3_file *f, int flags) { return SQLITE_READONLY; }
static int denyDelete(sqlite3_vfs *v, const char *name, int sync) { return SQLITE_READONLY; }
static int noControl(sqlite3_file *f, int op, void *arg) { return SQLITE_NOTFOUND; }
static int sectorSize(sqlite3_file *f) { return 4096; }
static int characteristics(sqlite3_file *f) { return 0; }

static const sqlite3_io_methods methods = {
    .iVersion = 1, .xClose = closeFile, .xRead = readPage, .xWrite = denyWrite,
    .xTruncate = denyTruncate, .xSync = denySync, .xFileSize = fileSize,
    .xLock = lockFile, .xUnlock = unlockFile, .xCheckReservedLock = reserved,
    .xFileControl = noControl, .xSectorSize = sectorSize,
    .xDeviceCharacteristics = characteristics
};

static sqlite3_vfs coldVFS;
static sqlite3_vfs *base;
static int registration = SQLITE_CANTOPEN;

static int openMain(sqlite3_vfs *v, const char *path, sqlite3_file *file, int flags, int *out) {
    file->pMethods = NULL;
    if (!path || !(flags & SQLITE_OPEN_MAIN_DB) || !(flags & SQLITE_OPEN_READONLY)
        || (flags & (SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_DELETEONCLOSE)))
        return SQLITE_CANTOPEN;
    sqlite3_file *f = source(file);
    f->pMethods = NULL;
    int rc = base->xOpen(base, path, f, flags, out);
    if (rc != SQLITE_OK) {
        if (f->pMethods) f->pMethods->xClose(f);
        return rc;
    }
    ((ColdFile *)file)->remaining = 64 * 1024 * 1024;
    file->pMethods = &methods;
    return SQLITE_OK;
}

static void registerVFS(void) {
    base = sqlite3_vfs_find("unix");
    if (!base) return;
    coldVFS = *base;
    coldVFS.pNext = NULL;
    coldVFS.zName = "bonsai-cold-threads";
    coldVFS.szOsFile = (int)offsetof(ColdFile, underlying) + base->szOsFile;
    coldVFS.xOpen = openMain;
    coldVFS.xDelete = denyDelete;
    registration = sqlite3_vfs_register(&coldVFS, 0);
}

int bonsai_open_threads(const char *path, sqlite3 **db) {
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    if (pthread_once(&once, registerVFS) != 0) return SQLITE_CANTOPEN;
    if (registration != SQLITE_OK) return registration;
    int flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_PRIVATECACHE | SQLITE_OPEN_NOFOLLOW;
    int rc = sqlite3_open_v2(path, db, flags, coldVFS.zName);
    if (rc != SQLITE_OK) return rc;

    // Inspect the original format through the same Unix handle. Closing a
    // separate descriptor can drop another reader's process-wide locks.
    sqlite3_file *file = NULL;
    rc = sqlite3_file_control(*db, "main", SQLITE_FCNTL_FILE_POINTER, &file);
    if (rc != SQLITE_OK || !file || file->pMethods != &methods) return SQLITE_CANTOPEN;
    ColdFile *cold = (ColdFile *)file;
    sqlite3_file *f = source(file);
    unsigned char format[2];
    cold->remaining -= sizeof(format);
    rc = f->pMethods->xRead(f, format, sizeof(format), 18);
    if (rc != SQLITE_OK) return rc;
    if (format[0] == 1 && format[1] == 1) return SQLITE_DONE;
    if (format[0] != 2 || format[1] != 2) return SQLITE_NOTADB;
    return SQLITE_OK;
}
