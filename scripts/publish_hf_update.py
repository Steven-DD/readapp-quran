#!/usr/bin/env python3
"""
RAPATCH1 binary incremental update generator & Hugging Face publisher.

Pure Python 3 standard-library implementation (zero pip dependencies).
Generates byte-exact binary patches matching Android `AppPatcher.kt`,
builds `manifest.json`, and atomically uploads the latest APK + patches
to Hugging Face Dataset `DingAI/readapp-quran-assets` while deleting
obsolete older `.apk` and `.patch` files under `releases/android/`.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import io
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
import zlib
from pathlib import Path
from typing import Dict, List, Optional, Tuple

MAGIC = b"RAPATCH1"
HEADER_STRUCT = struct.Struct("<8sQQ32s32s")
U64_STRUCT = struct.Struct("<Q")
COPY_OP_STRUCT = struct.Struct("<BQQ")
ADD_OP_STRUCT = struct.Struct("<BQ")
OP_EOF = 0x00
OP_COPY = 0x01
OP_ADD = 0x02

ANCHOR_LEN = 32
STRIDE = 16
BLOCK_ALIGN = 1024
MIN_MATCH_LEN = 64
MAX_CANDIDATES_PER_KEY = 4
MATCH_CHUNK = 65536
IO_CHUNK = 256 * 1024
LOCAL_FILE_HEADER_SIG = b"PK\x03\x04"

DEFAULT_REPO = "DingAI/readapp-quran-assets"
DEFAULT_HF_REMOTE_DIR = "releases/android"


def sha256_bytes(data: bytes) -> bytes:
    return hashlib.sha256(data).digest()


def sha256_file_hex(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(IO_CHUNK)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def format_bytes(num_bytes: int) -> str:
    if num_bytes < 1024:
        return f"{num_bytes} B"
    if num_bytes < 1024 * 1024:
        return f"{num_bytes / 1024:.1f} KB"
    return f"{num_bytes / (1024 * 1024):.2f} MB"


def _add_anchor(
    index: Dict[bytes, List[int]],
    data: bytes,
    offset: int,
    data_len: int,
) -> None:
    if offset < 0 or offset + ANCHOR_LEN > data_len:
        return
    key = data[offset : offset + ANCHOR_LEN]
    bucket = index.get(key)
    if bucket is None:
        index[key] = [offset]
    elif len(bucket) < MAX_CANDIDATES_PER_KEY and bucket[-1] != offset:
        bucket.append(offset)


def _parse_zip_entries(data: bytes) -> Dict[str, Tuple[int, int]]:
    """Returns mapping of entry_name -> (payload_offset, payload_size) from local headers."""
    entries: Dict[str, Tuple[int, int]] = {}
    data_len = len(data)
    pos = 0
    while True:
        found = data.find(LOCAL_FILE_HEADER_SIG, pos)
        if found == -1 or found + 30 > data_len:
            break
        flags, _comp_method, _mtime, _mdate, _crc, comp_size, _raw_size, fname_len, extra_len = (
            struct.unpack_from("<HHHHIIIHH", data, found + 6)
        )
        name_start = found + 30
        name_end = name_start + fname_len
        payload_start = name_end + extra_len
        if name_end <= data_len and payload_start <= data_len:
            try:
                name = data[name_start:name_end].decode("utf-8", errors="ignore")
            except Exception:
                name = ""
            if name and (flags & 0x08) == 0 and comp_size > 0 and payload_start + comp_size <= data_len:
                entries[name] = (payload_start, comp_size)
                pos = payload_start + comp_size
                continue
        pos = found + 4
    return entries


def _build_old_index(old_data: bytes) -> Dict[bytes, List[int]]:
    index: Dict[bytes, List[int]] = {}
    old_len = len(old_data)

    # 1. Index every ZIP local file header and its payload start.
    pos = 0
    while True:
        found = old_data.find(LOCAL_FILE_HEADER_SIG, pos)
        if found == -1 or found + 30 > old_len:
            break
        _add_anchor(index, old_data, found, old_len)
        fname_len, extra_len = struct.unpack_from("<HH", old_data, found + 26)
        payload_start = found + 30 + fname_len + extra_len
        _add_anchor(index, old_data, payload_start, old_len)
        pos = found + 4

    # 2. Index 1024-byte aligned anchors across the entire old file.
    for offset in range(0, max(0, old_len - ANCHOR_LEN + 1), BLOCK_ALIGN):
        _add_anchor(index, old_data, offset, old_len)

    return index


def _build_zip_stops(data: bytes) -> List[int]:
    """Sorted exact byte offsets of every ZIP local header and payload start."""
    stops: List[int] = []
    data_len = len(data)
    pos = 0
    while True:
        found = data.find(LOCAL_FILE_HEADER_SIG, pos)
        if found == -1 or found + 30 > data_len:
            break
        stops.append(found)
        fname_len, extra_len = struct.unpack_from("<HH", data, found + 26)
        payload_start = found + 30 + fname_len + extra_len
        if payload_start < data_len:
            stops.append(payload_start)
        pos = found + 4
    return stops


def _next_zip_stop_pos(stops: List[int], stop_idx: int, current_pos: int) -> Tuple[int, Optional[int]]:
    while stop_idx < len(stops) and stops[stop_idx] <= current_pos:
        stop_idx += 1
    if stop_idx < len(stops):
        return stop_idx, stops[stop_idx]
    return stop_idx, None


def _forward_match_len(
    old_data: bytes,
    old_off: int,
    new_data: bytes,
    new_off: int,
    initial: int = ANCHOR_LEN,
) -> int:
    max_len = min(len(old_data) - old_off, len(new_data) - new_off)
    matched = initial
    while matched < max_len:
        step = min(MATCH_CHUNK, max_len - matched)
        if old_data[old_off + matched : old_off + matched + step] == new_data[
            new_off + matched : new_off + matched + step
        ]:
            matched += step
            continue
        # Narrow down mismatch position within the current chunk.
        lo = 0
        hi = step
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if old_data[old_off + matched : old_off + matched + mid] == new_data[
                new_off + matched : new_off + matched + mid
            ]:
                lo = mid
            else:
                hi = mid - 1
        return matched + lo
    return matched


def _backward_match_len(
    old_data: bytes,
    old_off: int,
    literal_buf: bytearray,
    max_back: int = BLOCK_ALIGN,
) -> int:
    limit = min(old_off, len(literal_buf), max_back)
    if limit <= 0:
        return 0
    matched = 0
    while matched < limit:
        step = min(256, limit - matched)
        lit_start = len(literal_buf) - matched - step
        old_start = old_off - matched - step
        if old_data[old_start : old_start + step] == literal_buf[
            lit_start : lit_start + step
        ]:
            matched += step
            continue
        # Find exact byte boundary where mismatch starts going backward.
        for i in range(1, step + 1):
            if old_data[old_off - matched - i] != literal_buf[len(literal_buf) - matched - i]:
                return matched + i - 1
        return matched + step
    return matched


def _flush_literal(compressor: zlib.compressobj, out_file, literal_buf: bytearray) -> None:
    if not literal_buf:
        return
    out_file.write(compressor.compress(ADD_OP_STRUCT.pack(OP_ADD, len(literal_buf))))
    out_file.write(compressor.compress(bytes(literal_buf)))
    literal_buf.clear()


def generate_patch(old_path: Path, new_path: Path, patch_path: Path) -> Dict[str, object]:
    old_data = old_path.read_bytes()
    new_data = new_path.read_bytes()
    old_len = len(old_data)
    new_len = len(new_data)
    old_digest = sha256_bytes(old_data)
    new_digest = sha256_bytes(new_data)

    index = _build_old_index(old_data)
    new_zip_stops = _build_zip_stops(new_data)
    old_entries = _parse_zip_entries(old_data)
    new_entries = _parse_zip_entries(new_data)
    # Build payload-end lookup for modified same-named entries so shifted
    # intra-entry matches (e.g. libapp.so header shift) are recovered cleanly.
    shifted_entry_ranges: List[Tuple[int, int, int, int]] = []
    for name, (new_p_off, new_p_len) in new_entries.items():
        old_info = old_entries.get(name)
        if old_info is None:
            continue
        old_p_off, old_p_len = old_info
        if new_p_len >= 128 and old_p_len >= 128:
            if old_data[old_p_off : old_p_off + min(old_p_len, new_p_len)] != new_data[
                new_p_off : new_p_off + min(old_p_len, new_p_len)
            ]:
                shifted_entry_ranges.append((new_p_off, new_p_off + new_p_len, old_p_off, old_p_len))
    shifted_entry_ranges.sort()

    patch_path.parent.mkdir(parents=True, exist_ok=True)

    compressor = zlib.compressobj(level=6)
    literal_buf = bytearray()
    copy_bytes = 0
    add_bytes = 0
    copy_ops = 0
    add_ops = 0

    def emit_copy(old_off: int, fwd_len: int, back_len: int) -> None:
        nonlocal copy_bytes, add_bytes, copy_ops, add_ops
        if back_len > 0:
            del literal_buf[-back_len:]
        if literal_buf:
            add_bytes += len(literal_buf)
            add_ops += 1
            _flush_literal(compressor, out_f, literal_buf)
        copy_off = old_off - back_len
        out_f.write(compressor.compress(COPY_OP_STRUCT.pack(OP_COPY, copy_off, back_len + fwd_len)))
        copy_bytes += back_len + fwd_len
        copy_ops += 1

    with patch_path.open("wb") as out_f:
        out_f.write(HEADER_STRUCT.pack(MAGIC, old_len, new_len, old_digest, new_digest))

        pos = 0
        stop_idx = 0
        shifted_idx = 0
        while pos <= new_len - ANCHOR_LEN:
            # Advance shifted_idx past entries that already ended.
            while shifted_idx < len(shifted_entry_ranges) and shifted_entry_ranges[shifted_idx][1] <= pos:
                shifted_idx += 1

            # If we are at the start of a modified same-named ZIP entry, run a
            # fast entry-local anchor search to detect shifted byte runs.
            if (
                shifted_idx < len(shifted_entry_ranges)
                and pos == shifted_entry_ranges[shifted_idx][0]
            ):
                n_start, n_end, o_start, o_len = shifted_entry_ranges[shifted_idx]
                local_probe_end = min(n_end - ANCHOR_LEN, n_start + 4096)
                old_slice_end = o_start + o_len
                best_hit = None
                for probe in range(n_start, max(n_start, local_probe_end) + 1, 1):
                    needle = new_data[probe : probe + ANCHOR_LEN]
                    found_rel = old_data.find(needle, o_start, old_slice_end)
                    if found_rel != -1:
                        fwd = _forward_match_len(old_data, found_rel, new_data, probe, ANCHOR_LEN)
                        if fwd >= MIN_MATCH_LEN:
                            best_hit = (probe, found_rel, fwd)
                            break
                if best_hit is not None:
                    probe, found_rel, fwd = best_hit
                    if probe > pos:
                        literal_buf.extend(new_data[pos:probe])
                        pos = probe
                    back_len = _backward_match_len(old_data, found_rel, literal_buf, BLOCK_ALIGN)
                    emit_copy(found_rel, fwd, back_len)
                    pos += fwd
                    continue

            key = new_data[pos : pos + ANCHOR_LEN]
            candidates = index.get(key)
            best_old_off = -1
            best_fwd_len = 0

            if candidates:
                for cand_off in candidates:
                    fwd = _forward_match_len(old_data, cand_off, new_data, pos, ANCHOR_LEN)
                    if fwd > best_fwd_len:
                        best_fwd_len = fwd
                        best_old_off = cand_off

            if best_old_off >= 0:
                back_len = _backward_match_len(old_data, best_old_off, literal_buf, BLOCK_ALIGN)
                total_len = back_len + best_fwd_len
                if total_len >= MIN_MATCH_LEN:
                    emit_copy(best_old_off, best_fwd_len, back_len)
                    pos += best_fwd_len
                    continue

            step = min(STRIDE, new_len - pos)
            stop_idx, next_stop = _next_zip_stop_pos(new_zip_stops, stop_idx, pos)
            if next_stop is not None and next_stop < pos + step:
                step = next_stop - pos
            literal_buf.extend(new_data[pos : pos + step])
            pos += step

            # Bound memory usage by flushing very large literal buffers.
            if len(literal_buf) >= 2 * 1024 * 1024:
                add_bytes += len(literal_buf)
                add_ops += 1
                _flush_literal(compressor, out_f, literal_buf)

        if pos < new_len:
            literal_buf.extend(new_data[pos:new_len])
        if literal_buf:
            add_bytes += len(literal_buf)
            add_ops += 1
            _flush_literal(compressor, out_f, literal_buf)

        out_f.write(compressor.compress(bytes([OP_EOF])))
        out_f.write(compressor.flush())

    # Immediately verify exact byte-for-byte round-trip.
    verified_sha = apply_patch_verify(old_path, patch_path, expected_new_sha256=new_digest.hex())
    patch_size = patch_path.stat().st_size
    patch_sha = sha256_file_hex(patch_path)

    return {
        "oldSize": old_len,
        "newSize": new_len,
        "oldSha256": old_digest.hex(),
        "newSha256": verified_sha,
        "patchSize": patch_size,
        "patchSha256": patch_sha,
        "copyBytes": copy_bytes,
        "addBytes": add_bytes,
        "copyOps": copy_ops,
        "addOps": add_ops,
    }


def _read_exact(stream: io.BufferedIOBase, length: int) -> bytes:
    chunks = bytearray()
    remaining = length
    while remaining > 0:
        chunk = stream.read(remaining)
        if not chunk:
            raise EOFError(f"Unexpected EOF reading {length} bytes (got {len(chunks)})")
        chunks.extend(chunk)
        remaining -= len(chunk)
    return bytes(chunks)


def apply_patch_verify(
    old_path: Path,
    patch_path: Path,
    output_path: Optional[Path] = None,
    expected_new_sha256: Optional[str] = None,
) -> str:
    old_data = old_path.read_bytes()
    with patch_path.open("rb") as pf:
        header = pf.read(HEADER_STRUCT.size)
        if len(header) != HEADER_STRUCT.size:
            raise ValueError("Patch header truncated")
        magic, old_size, new_size, old_sha_raw, new_sha_raw = HEADER_STRUCT.unpack(header)
        if magic != MAGIC:
            raise ValueError(f"Invalid magic header: {magic!r}")
        if len(old_data) != old_size:
            raise ValueError(f"Old file size mismatch: {len(old_data)} != {old_size}")
        if sha256_bytes(old_data) != old_sha_raw:
            raise ValueError("Old file SHA-256 mismatch")

        decompressed = zlib.decompress(pf.read())

    stream = io.BytesIO(decompressed)
    out_digest = hashlib.sha256()
    bytes_written = 0
    out_fh = output_path.open("wb") if output_path is not None else None
    try:
        saw_eof = False
        while True:
            op_raw = stream.read(1)
            if not op_raw:
                raise EOFError("Missing EOF opcode")
            op = op_raw[0]
            if op == OP_EOF:
                saw_eof = True
                break
            elif op == OP_COPY:
                old_off, length = struct.unpack("<QQ", _read_exact(stream, 16))
                if old_off + length > old_size or bytes_written + length > new_size:
                    raise ValueError("COPY op out of bounds")
                segment = old_data[old_off : old_off + length]
                out_digest.update(segment)
                if out_fh is not None:
                    out_fh.write(segment)
                bytes_written += length
            elif op == OP_ADD:
                (length,) = U64_STRUCT.unpack(_read_exact(stream, 8))
                if bytes_written + length > new_size:
                    raise ValueError("ADD op exceeds target size")
                segment = _read_exact(stream, length)
                out_digest.update(segment)
                if out_fh is not None:
                    out_fh.write(segment)
                bytes_written += length
            else:
                raise ValueError(f"Unknown opcode: 0x{op:02x}")

        if not saw_eof or bytes_written != new_size:
            raise ValueError(f"Size mismatch: written={bytes_written} expected={new_size}")
    finally:
        if out_fh is not None:
            out_fh.close()

    actual_new_sha = out_digest.hexdigest()
    header_new_sha = new_sha_raw.hex()
    if actual_new_sha != header_new_sha:
        raise ValueError(f"New SHA mismatch: {actual_new_sha} != {header_new_sha}")
    if expected_new_sha256 and actual_new_sha != expected_new_sha256.lower():
        raise ValueError(f"Expected SHA mismatch: {actual_new_sha} != {expected_new_sha256}")
    return actual_new_sha


def _infer_version_from_apk(apk_path: Path) -> Tuple[str, int]:
    meta_path = apk_path.with_suffix(apk_path.suffix + ".meta.json")
    if meta_path.exists():
        try:
            meta = json.loads(meta_path.read_text(encoding="utf-8"))
            vname = str(meta.get("versionName", "")).strip()
            vcode = int(meta.get("versionCode", 0))
            if vname and vcode > 0:
                return vname, vcode
        except Exception:
            pass

    name = apk_path.stem
    m = re.search(r"v?(\d+\.\d+\.\d+(?:-[A-Za-z0-9.]+)?)[_-](\d+)", name)
    if m:
        return m.group(1), int(m.group(2))
    m_ver = re.search(r"v?(\d+\.\d+\.\d+(?:-[A-Za-z0-9.]+)?)", name)
    m_code = re.search(r"(?:^|[_-])(\d{3,6})(?:$|[_-])", name)
    return (
        m_ver.group(1) if m_ver else name,
        int(m_code.group(1)) if m_code else 0,
    )


def _find_hf_cli(explicit: Optional[str]) -> str:
    if explicit:
        return explicit
    found = shutil.which("hf")
    if found:
        return found
    win_default = Path.home() / ".local" / "bin" / "hf.exe"
    if win_default.exists():
        return str(win_default)
    raise FileNotFoundError("Could not locate `hf` CLI. Pass --hf-cli explicitly.")


def _run_self_test() -> int:
    print("Running RAPATCH1 self-test on synthetic APK-like ZIP archives...")
    rng_seed = hashlib.sha256(b"readapp-quran-rapatch-selftest").digest()
    # Build deterministic pseudo-random incompressible payload (~512 KB, like qcf4.zip).
    static_font_blob = bytearray()
    block = rng_seed
    while len(static_font_blob) < 512 * 1024:
        block = hashlib.sha256(block).digest()
        static_font_blob.extend(block)
    static_font_blob = bytes(static_font_blob)

    old_libapp = b"LIBAPP_V1_" + (static_font_blob[:48 * 1024])
    new_libapp = b"LIBAPP_V2_UPDATED_" + (static_font_blob[:48 * 1024]) + b"_EXTRA_TAIL" * 300

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        old_zip = tmp_dir / "old.apk"
        new_zip = tmp_dir / "new.apk"
        patch_file = tmp_dir / "old-to-new.patch"
        rebuilt = tmp_dir / "rebuilt.apk"

        with zipfile.ZipFile(old_zip, "w", compression=zipfile.ZIP_STORED) as zf:
            zf.writestr(zipfile.ZipInfo("assets/qcf4.zip", date_time=(2026, 1, 1, 0, 0, 0)), static_font_blob)
            zf.writestr(zipfile.ZipInfo("lib/arm64-v8a/libapp.so", date_time=(2026, 1, 1, 0, 0, 0)), old_libapp)
            zf.writestr(zipfile.ZipInfo("res/meta.txt", date_time=(2026, 1, 1, 0, 0, 0)), b"version=1\n" * 200)

        with zipfile.ZipFile(new_zip, "w", compression=zipfile.ZIP_STORED) as zf:
            # Shift entry order + timestamp to mimic real APK layout changes.
            zf.writestr(zipfile.ZipInfo("res/meta.txt", date_time=(2026, 2, 1, 0, 0, 0)), b"version=2\n" * 200)
            zf.writestr(zipfile.ZipInfo("lib/arm64-v8a/libapp.so", date_time=(2026, 2, 1, 0, 0, 0)), new_libapp)
            zf.writestr(zipfile.ZipInfo("assets/qcf4.zip", date_time=(2026, 2, 1, 0, 0, 0)), static_font_blob)

        stats = generate_patch(old_zip, new_zip, patch_file)
        rebuilt_sha = apply_patch_verify(old_zip, patch_file, output_path=rebuilt)
        expected_sha = sha256_file_hex(new_zip)
        assert rebuilt_sha == expected_sha, f"Mismatch: {rebuilt_sha} != {expected_sha}"
        assert rebuilt.read_bytes() == new_zip.read_bytes()

        ratio = (1.0 - stats["patchSize"] / stats["newSize"]) * 100.0
        print(
            f"PASS: new={format_bytes(stats['newSize'])} | "
            f"patch={format_bytes(stats['patchSize'])} | "
            f"saved={ratio:.1f}% | "
            f"copy={format_bytes(stats['copyBytes'])} ({stats['copyOps']} ops) | "
            f"sha256={rebuilt_sha[:16]}..."
        )
        assert stats["patchSize"] < stats["newSize"] * 0.25, (
            f"Patch not small enough: {stats['patchSize']} vs {stats['newSize']}"
        )
    return 0


def _collect_prev_apks(
    new_apk: Path,
    new_sha: str,
    explicit_prev: List[str],
    archive_dir: Optional[Path],
    max_patches: int,
) -> List[Path]:
    candidates: List[Path] = []
    seen = {new_sha}

    for item in explicit_prev:
        p = Path(item)
        if p.exists() and p.is_file():
            sha = sha256_file_hex(p)
            if sha not in seen:
                seen.add(sha)
                candidates.append(p)

    if archive_dir and archive_dir.exists():
        found = sorted(
            [p for p in archive_dir.glob("*.apk") if p.resolve() != new_apk.resolve()],
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )
        for p in found:
            if len(candidates) >= max_patches:
                break
            sha = sha256_file_hex(p)
            if sha not in seen:
                seen.add(sha)
                candidates.append(p)

    return candidates[:max_patches]


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Build RAPATCH1 incremental APK patches & publish latest Android release to Hugging Face.",
    )
    parser.add_argument("--self-test", action="store_true", help="Run built-in synthetic round-trip self-test.")
    parser.add_argument("--apk", type=Path, help="Path to new signed release APK.")
    parser.add_argument("--version-name", type=str, help="New version name, e.g. 0.6.0")
    parser.add_argument("--version-code", type=int, help="New Android versionCode, e.g. 8060")
    parser.add_argument("--notes", nargs="*", default=[], help="Release note bullet items.")
    parser.add_argument("--notes-file", type=Path, help="UTF-8 text file with one release note per line.")
    parser.add_argument("--prev-apks", nargs="*", default=[], help="Explicit previous signed APK paths.")
    parser.add_argument("--archive-dir", type=Path, help="Local directory storing previous signed APKs.")
    parser.add_argument("--max-patches", type=int, default=3, help="Max previous versions to generate patches for.")
    parser.add_argument("--min-supported-code", type=int, default=0, help="Force update below this versionCode.")
    parser.add_argument("--force-update", action="store_true", help="Mark release as mandatory.")
    parser.add_argument("--fallback-url", action="append", default=[], help="Optional extra full APK mirror URL.")
    parser.add_argument("--repo", type=str, default=DEFAULT_REPO, help="Hugging Face dataset repo ID.")
    parser.add_argument("--hf-cli", type=str, help="Explicit path to `hf` CLI executable.")
    parser.add_argument("--staging-dir", type=Path, help="Optional persistent staging output directory.")
    parser.add_argument("--dry-run", action="store_true", help="Generate manifest & patches without uploading.")
    parser.add_argument("--upload", action="store_true", help="Upload staging directory and prune obsolete APKs/patches on HF.")
    args = parser.parse_args()

    if args.self_test:
        return _run_self_test()

    if not args.apk or not args.version_name or not args.version_code:
        parser.error("--apk, --version-name, and --version-code are required (or pass --self-test).")

    new_apk = args.apk.resolve()
    if not new_apk.exists():
        raise FileNotFoundError(f"APK not found: {new_apk}")

    notes = [n.strip() for n in args.notes if n.strip()]
    if args.notes_file and args.notes_file.exists():
        for line in args.notes_file.read_text(encoding="utf-8").splitlines():
            clean = line.strip().lstrip("-*•").strip()
            if clean:
                notes.append(clean)

    new_size = new_apk.stat().st_size
    new_sha = sha256_file_hex(new_apk)
    apk_filename = f"readapp-quran-v{args.version_name}-arm64-v8a.apk"

    temp_ctx = None
    if args.staging_dir:
        staging_dir = args.staging_dir.resolve()
        if staging_dir.exists():
            shutil.rmtree(staging_dir)
        staging_dir.mkdir(parents=True, exist_ok=True)
    else:
        temp_ctx = tempfile.TemporaryDirectory(prefix="readapp_hf_release_")
        staging_dir = Path(temp_ctx.name)

    try:
        patches_dir = staging_dir / "patches"
        patches_dir.mkdir(parents=True, exist_ok=True)
        shutil.copy2(new_apk, staging_dir / apk_filename)

        prev_apks = _collect_prev_apks(
            new_apk=new_apk,
            new_sha=new_sha,
            explicit_prev=args.prev_apks,
            archive_dir=args.archive_dir.resolve() if args.archive_dir else None,
            max_patches=max(0, args.max_patches),
        )

        patch_entries: List[Dict[str, object]] = []
        for prev_apk in prev_apks:
            prev_vname, prev_vcode = _infer_version_from_apk(prev_apk)
            patch_name = f"{prev_vcode or prev_apk.stem}-to-{args.version_code}.patch"
            patch_path = patches_dir / patch_name
            print(f"Generating patch: {prev_apk.name} -> {new_apk.name} ...")
            stats = generate_patch(prev_apk, new_apk, patch_path)
            if stats["patchSize"] >= new_size:
                print(
                    f"  Skipping patch {patch_name}: {format_bytes(stats['patchSize'])} "
                    f">= full APK {format_bytes(new_size)}"
                )
                patch_path.unlink(missing_ok=True)
                continue

            saved_pct = (1.0 - stats["patchSize"] / new_size) * 100.0
            print(
                f"  OK {patch_name}: {format_bytes(stats['patchSize'])} "
                f"(saves {saved_pct:.1f}% vs full APK)"
            )
            patch_entries.append(
                {
                    "fromVersionName": prev_vname,
                    "fromVersionCode": prev_vcode,
                    "baseSha256": stats["oldSha256"],
                    "patchUrl": f"patches/{patch_name}",
                    "patchSize": stats["patchSize"],
                    "patchSha256": stats["patchSha256"],
                    "targetSha256": new_sha,
                }
            )

        manifest = {
            "latestVersionName": args.version_name,
            "latestVersionCode": args.version_code,
            "minSupportedVersionCode": args.min_supported_code,
            "forceUpdate": bool(args.force_update),
            "publishedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
            "releaseNotes": notes,
            "fullApk": {
                "url": apk_filename,
                "size": new_size,
                "sha256": new_sha,
                "fallbackUrls": [u.strip() for u in args.fallback_url if u.strip()],
            },
            "patches": patch_entries,
        }

        manifest_path = staging_dir / "manifest.json"
        manifest_path.write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

        # Save new APK + metadata into local archive for future patch generation.
        if args.archive_dir:
            arch = args.archive_dir.resolve()
            arch.mkdir(parents=True, exist_ok=True)
            archived_apk = arch / f"readapp-quran-v{args.version_name}-{args.version_code}-arm64-v8a.apk"
            if archived_apk.resolve() != new_apk.resolve():
                shutil.copy2(new_apk, archived_apk)
            meta_file = archived_apk.with_suffix(archived_apk.suffix + ".meta.json")
            meta_file.write_text(
                json.dumps(
                    {
                        "versionName": args.version_name,
                        "versionCode": args.version_code,
                        "sha256": new_sha,
                        "size": new_size,
                    },
                    indent=2,
                )
                + "\n",
                encoding="utf-8",
            )

        print("\n=== Release Summary ===")
        print(f"Version : v{args.version_name} ({args.version_code})")
        print(f"Full APK: {apk_filename} ({format_bytes(new_size)}) sha256={new_sha[:16]}...")
        print(f"Patches : {len(patch_entries)}")
        for entry in patch_entries:
            saved = new_size - int(entry["patchSize"])
            print(
                f"  - {entry['patchUrl']}: {format_bytes(int(entry['patchSize']))} "
                f"(saves {format_bytes(saved)})"
            )
        print(f"HF keep : {DEFAULT_HF_REMOTE_DIR}/manifest.json, {apk_filename}, {len(patch_entries)} patch(es)")
        print(f"HF prune: --delete '*.apk' --delete 'patches/*.patch' (cleans obsolete releases)")

        if args.upload and not args.dry_run:
            hf_cli = _find_hf_cli(args.hf_cli)
            cmd = [
                hf_cli,
                "upload",
                args.repo,
                str(staging_dir),
                DEFAULT_HF_REMOTE_DIR,
                "--repo-type",
                "dataset",
                "--delete",
                "*.apk",
                "--delete",
                "patches/*.patch",
                "--commit-message",
                f"Release Android v{args.version_name} ({args.version_code}) & clean old packages",
            ]
            print("\nRunning:", " ".join(cmd))
            subprocess.run(cmd, check=True)
            print("Upload & cleanup completed.")
        else:
            print("\nDry run mode: skipped Hugging Face upload (pass --upload to publish).")
    finally:
        if temp_ctx is not None:
            temp_ctx.cleanup()

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
