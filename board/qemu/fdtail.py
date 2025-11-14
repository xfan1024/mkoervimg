#!/usr/bin/env python3
import os
import sys
import stat
import fcntl
import argparse

CHUNK_SIZE = 64 * 1024

def count_trailing_ff(data: bytes) -> int:
    # count consecutive 0xFF bytes at the end of data
    return len(data) - len(data.rstrip(b'\xFF'))

def count_trailing_ff_in_file(f, size: int, chunk_size: int = CHUNK_SIZE) -> int:
    # scan file backwards in chunks and sum trailing 0xFF
    zeros = 0
    position = size
    while position > 0:
        read_size = min(chunk_size, position)
        position -= read_size
        f.seek(position)
        data = f.read(read_size)
        if not data:
            break
        trailing = count_trailing_ff(data)
        zeros += trailing
        if trailing < len(data):
            break
    return zeros

def trim_trailing_ff(path: str, dry_run: bool = False, chunk_size: int = CHUNK_SIZE) -> int:
    fd = os.open(path, os.O_RDWR)
    try:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode):
            raise ValueError("not a regular file")
        size = st.st_size
        if size == 0:
            return 0
        with os.fdopen(fd, "r+b", closefd=False) as f:
            try:
                fcntl.flock(f.fileno(), fcntl.LOCK_EX)
            except OSError:
                pass
            trailing = count_trailing_ff_in_file(f, size, chunk_size)
            if trailing == 0:
                return 0
            if dry_run:
                return trailing
            f.truncate(size - trailing)
            return trailing
    finally:
        try:
            os.close(fd)
        except Exception:
            pass

def pad_file_ff(path: str, new_length: int, chunk: bytes) -> int:
    fd = os.open(path, os.O_RDWR)
    try:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode):
            raise ValueError("not a regular file")
        size = st.st_size
        if new_length <= size:
            return 0
        with os.fdopen(fd, "r+b", closefd=False) as f:
            f.seek(size)
            to_write = new_length - size
            while to_write > 0:
                w = min(to_write, len(chunk))
                f.write(chunk[:w])
                to_write -= w
            return new_length - size
    finally:
        try:
            os.close(fd)
        except Exception:
            pass

def main(argv):
    parser = argparse.ArgumentParser(description="Operate on file tail bytes")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--trim", action="store_true", help="trim trailing 0xFF bytes")
    group.add_argument("--pad", type=int, help="pad file to at least this length with 0xFF")
    parser.add_argument("files", nargs="+")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args(argv[1:])

    any_error = False

    pad_chunk = None
    if args.pad:
        pad_chunk = b'\xFF' * CHUNK_SIZE

    for path in args.files:
        try:
            if args.trim:
                result = trim_trailing_ff(path, dry_run=args.dry_run)
                action = "trimmed"
            else:
                result = pad_file_ff(path, args.pad, pad_chunk)
                action = "padded"
        except Exception as e:
            any_error = True
            print(f"{path}: error: {e}", file=sys.stderr)
            continue

        if args.dry_run:
            print(f"{path}: would {action} {result} bytes")
        else:
            print(f"{path}: {action} {result} bytes")

    return 1 if any_error else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv))
