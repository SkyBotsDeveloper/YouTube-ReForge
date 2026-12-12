#!/usr/bin/env python3
"""Read-only APK structure and v2/v3/v3.1 signature inspector.

This is a local diagnostic. Release pipelines must still verify with Google's
Android apksigner; this script deliberately cannot establish publisher identity
without a separately supplied certificate fingerprint.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
import zipfile
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import dsa, ec, padding, rsa


APK_SIG_MAGIC = b"APK Sig Block 42"
SCHEME_IDS = {0x7109871A: "v2", 0xF05368C0: "v3", 0x1B93AD61: "v3.1"}
HASHES = {0x0101: hashes.SHA256, 0x0102: hashes.SHA512,
          0x0103: hashes.SHA256, 0x0104: hashes.SHA512,
          0x0201: hashes.SHA256, 0x0202: hashes.SHA512,
          0x0301: hashes.SHA256}
ALGORITHM_RANK = {0x0102: 7, 0x0202: 6, 0x0104: 5, 0x0101: 4,
                  0x0201: 3, 0x0301: 2, 0x0103: 1}
RESOURCE_IDS = {0x0101020C: "minSdkVersion", 0x0101021B: "versionCode",
                0x0101021C: "versionName", 0x01010576: "versionCodeMajor"}


class InspectError(Exception):
    pass


def u16(data: bytes, pos: int) -> int:
    if pos + 2 > len(data):
        raise InspectError("Truncated 16-bit field.")
    return struct.unpack_from("<H", data, pos)[0]


def u32(data: bytes, pos: int) -> int:
    if pos + 4 > len(data):
        raise InspectError("Truncated 32-bit field.")
    return struct.unpack_from("<I", data, pos)[0]


def u64(data: bytes, pos: int) -> int:
    if pos + 8 > len(data):
        raise InspectError("Truncated 64-bit field.")
    return struct.unpack_from("<Q", data, pos)[0]


def lp(data: bytes, pos: int) -> tuple[bytes, int]:
    size = u32(data, pos)
    start, end = pos + 4, pos + 4 + size
    if end > len(data):
        raise InspectError("Length-prefixed field exceeds its containing block.")
    return data[start:end], end


def lp_sequence(data: bytes) -> list[bytes]:
    result, pos = [], 0
    while pos < len(data):
        value, pos = lp(data, pos)
        result.append(value)
    if pos != len(data):
        raise InspectError("Malformed length-prefixed sequence.")
    return result


def find_signing_block(data: bytes) -> tuple[int, int, dict[int, bytes], int, int]:
    floor = max(0, len(data) - 65557)
    eocd = data.rfind(b"PK\x05\x06", floor)
    if eocd < 0 or eocd + 22 > len(data):
        raise InspectError("ZIP End of Central Directory record is missing.")
    comment_len = u16(data, eocd + 20)
    if eocd + 22 + comment_len != len(data):
        raise InspectError("ZIP EOCD comment length or trailing bytes are invalid.")
    cd_offset = u32(data, eocd + 16)
    if cd_offset < 24 or cd_offset > eocd:
        raise InspectError("ZIP central-directory offset is invalid or requires ZIP64.")
    if data[cd_offset - 16:cd_offset] != APK_SIG_MAGIC:
        raise InspectError("APK signing block is absent.")
    block_size = u64(data, cd_offset - 24)
    block_start = cd_offset - (block_size + 8)
    if block_start < 0 or u64(data, block_start) != block_size:
        raise InspectError("APK signing-block size fields do not match.")
    pairs: dict[int, bytes] = {}
    pos, end = block_start + 8, cd_offset - 24
    while pos < end:
        pair_size = u64(data, pos)
        pos += 8
        if pair_size < 4 or pos + pair_size > end:
            raise InspectError("Malformed APK signing-block pair.")
        ident = u32(data, pos)
        if ident in pairs:
            raise InspectError(f"Duplicate APK signing-block ID 0x{ident:08x}.")
        pairs[ident] = data[pos + 4:pos + pair_size]
        pos += pair_size
    if pos != end:
        raise InspectError("APK signing block does not end at the central directory.")
    return block_start, cd_offset, pairs, eocd, comment_len


def digest_contents(data: bytes, block_start: int, cd_offset: int, eocd: int,
                    hash_ctor) -> bytes:
    eocd_bytes = bytearray(data[eocd:])
    struct.pack_into("<I", eocd_bytes, 16, block_start)
    sections = (data[:block_start], data[cd_offset:eocd], bytes(eocd_bytes))
    chunks = []
    for section in sections:
        for start in range(0, len(section), 1_048_576):
            chunk = section[start:start + 1_048_576]
            h = hashes.Hash(hash_ctor())
            h.update(b"\xa5")
            h.update(struct.pack("<I", len(chunk)))
            h.update(chunk)
            chunks.append(h.finalize())
    if len(chunks) > 0xFFFFFFFF:
        raise InspectError("APK has too many signature-digest chunks.")
    root = hashes.Hash(hash_ctor())
    root.update(b"\x5a")
    root.update(struct.pack("<I", len(chunks)))
    for chunk_hash in chunks:
        root.update(chunk_hash)
    return root.finalize()


def parse_algorithm_records(sequence: bytes) -> list[tuple[int, bytes]]:
    records = []
    for item in lp_sequence(sequence):
        if len(item) < 4:
            raise InspectError("Signature algorithm record is truncated.")
        ident = u32(item, 0)
        value, pos = lp(item, 4)
        if pos != len(item):
            raise InspectError("Unexpected trailing data in signature record.")
        records.append((ident, value))
    return records


def verify_public_key(public_key, alg: int, signature: bytes, signed_data: bytes) -> None:
    digest = HASHES.get(alg)
    if digest is None:
        raise InspectError(f"Unsupported signature algorithm 0x{alg:04x}.")
    if isinstance(public_key, rsa.RSAPublicKey):
        if alg in (0x0101, 0x0102):
            public_key.verify(signature, signed_data,
                              padding.PSS(mgf=padding.MGF1(digest()),
                                          salt_length=digest().digest_size), digest())
        elif alg in (0x0103, 0x0104):
            public_key.verify(signature, signed_data, padding.PKCS1v15(), digest())
        else:
            raise InspectError(f"RSA key does not match algorithm 0x{alg:04x}.")
    elif isinstance(public_key, ec.EllipticCurvePublicKey) and alg in (0x0201, 0x0202):
        public_key.verify(signature, signed_data, ec.ECDSA(digest()))
    elif isinstance(public_key, dsa.DSAPublicKey) and alg == 0x0301:
        public_key.verify(signature, signed_data, digest())
    else:
        raise InspectError(f"Public key type does not match algorithm 0x{alg:04x}.")


def signer_records(value: bytes, scheme: str):
    outer = lp(value, 0)
    signer_sequence, pos = outer
    if pos != len(value):
        raise InspectError(f"Unexpected trailing bytes in APK signature scheme {scheme}.")
    for signer in lp_sequence(signer_sequence):
        signed_data, pos = lp(signer, 0)
        if scheme == "v2":
            signature_sequence, pos = lp(signer, pos)
            public_key_bytes, pos = lp(signer, pos)
            signed_pos = 0
            digests, signed_pos = lp(signed_data, signed_pos)
            cert_seq, signed_pos = lp(signed_data, signed_pos)
            attrs, signed_pos = lp(signed_data, signed_pos)
            # Android's parser slices the three documented fields and ignores
            # any signed extension bytes appended by a newer producer.
            signer_min = signer_max = None
            signed_bytes = signed_data
        else:
            signer_min, signer_max = u32(signer, pos), u32(signer, pos + 4)
            pos += 8
            signature_sequence, pos = lp(signer, pos)
            public_key_bytes, pos = lp(signer, pos)
            signed_pos = 0
            digests, signed_pos = lp(signed_data, signed_pos)
            cert_seq, signed_pos = lp(signed_data, signed_pos)
            signed_min, signed_max = u32(signed_data, signed_pos), u32(signed_data, signed_pos + 4)
            signed_pos += 8
            attrs, signed_pos = lp(signed_data, signed_pos)
            if signed_pos != len(signed_data) or (signed_min, signed_max) != (signer_min, signer_max):
                raise InspectError(f"APK {scheme} SDK ranges are malformed or inconsistent.")
            signed_bytes = signed_data
        if pos != len(signer):
            raise InspectError(f"Unexpected fields in APK {scheme} signer.")
        digest_records = parse_algorithm_records(digests)
        signature_records = parse_algorithm_records(signature_sequence)
        digest_ids = [ident for ident, _ in digest_records]
        signature_ids = [ident for ident, _ in signature_records]
        if digest_ids != signature_ids or not digest_ids:
            raise InspectError(f"APK {scheme} digest and signature algorithms differ.")
        certs = lp_sequence(cert_seq)
        if not certs:
            raise InspectError(f"APK {scheme} signer has no X.509 certificate.")
        certificate = x509.load_der_x509_certificate(certs[0])
        public_key = serialization.load_der_public_key(public_key_bytes)
        cert_spki = certificate.public_key().public_bytes(
            serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
        if cert_spki != public_key_bytes:
            raise InspectError(f"APK {scheme} public key does not match its signer certificate.")
        attrs_records = lp_sequence(attrs)
        attributes = []
        # Refuse malformed attributes while preserving undocumented source-stamp metadata.
        for attribute in attrs_records:
            if len(attribute) < 4:
                raise InspectError(f"APK {scheme} contains a truncated signed attribute.")
            attributes.append((u32(attribute, 0), attribute[4:]))
        yield {
            "scheme": scheme, "minSdk": signer_min, "maxSdk": signer_max,
            "certificate": certificate, "public_key": public_key,
            "signed_bytes": signed_bytes,
            "digests": dict(digest_records), "signatures": dict(signature_records),
            "attributes": attributes,
        }


def verify_rotation_lineage(value: bytes) -> list[dict]:
    """Verify the Android v3 proof-of-rotation chain, oldest certificate first."""
    if len(value) < 4 or u32(value, 0) != 1:
        raise InspectError("Unsupported or malformed APK signing-certificate lineage.")
    levels, pos = [], 4
    previous_certificate = None
    previous_next_algorithm = None
    while pos < len(value):
        level, pos = lp(value, pos)
        signed_data, cursor = lp(level, 0)
        flags, next_algorithm = u32(level, cursor), u32(level, cursor + 4)
        signature, cursor = lp(level, cursor + 8)
        if cursor != len(level):
            raise InspectError("Trailing bytes in APK signing-certificate lineage level.")
        cert_der, signed_pos = lp(signed_data, 0)
        signed_algorithm = u32(signed_data, signed_pos)
        if signed_pos + 4 != len(signed_data):
            raise InspectError("Malformed signed data in APK rotation lineage.")
        certificate = x509.load_der_x509_certificate(cert_der)
        if not levels:
            if signed_algorithm != 0 or signature:
                raise InspectError("APK rotation lineage root has an invalid parent signature.")
        else:
            if signed_algorithm != previous_next_algorithm or not signature:
                raise InspectError("APK rotation lineage signature algorithm chain is inconsistent.")
            try:
                verify_public_key(previous_certificate.public_key(), signed_algorithm,
                                  signature, signed_data)
            except Exception as exc:
                raise InspectError(f"APK key-rotation proof did not verify: {exc}") from exc
        levels.append({"certificateSha256": certificate.fingerprint(hashes.SHA256()).hex().upper(),
                       "certificateSha1": certificate.fingerprint(hashes.SHA1()).hex().upper(),
                       "certificateSubject": certificate.subject.rfc4514_string(),
                       "flags": flags, "verified": True})
        previous_certificate = certificate
        previous_next_algorithm = next_algorithm
    if len(levels) < 2 or previous_next_algorithm != 0:
        raise InspectError("APK rotation lineage is incomplete or has an invalid terminal level.")
    return levels


def verify_scheme(data: bytes, ident: int, value: bytes, block_start: int,
                  cd_offset: int, eocd: int) -> list[dict]:
    scheme = SCHEME_IDS[ident]
    parsed = list(signer_records(value, scheme))
    if not parsed:
        raise InspectError(f"APK {scheme} signing block has no signers.")
    for signer in parsed:
        supported = [a for a in signer["signatures"] if a in HASHES]
        if not supported:
            raise InspectError(f"APK {scheme} signer has no supported signature algorithm.")
        algorithm = max(supported, key=lambda x: ALGORITHM_RANK.get(x, 0))
        try:
            verify_public_key(signer["public_key"], algorithm,
                              signer["signatures"][algorithm], signer["signed_bytes"])
        except Exception as exc:
            raise InspectError(f"APK {scheme} signature verification failed: {exc}") from exc
        computed = digest_contents(data, block_start, cd_offset, eocd, HASHES[algorithm])
        if signer["digests"].get(algorithm) != computed:
            raise InspectError(f"APK {scheme} signed content digest does not match.")
        signer["verifiedAlgorithm"] = f"0x{algorithm:04x}"
        signer["certificateSha256"] = signer["certificate"].fingerprint(hashes.SHA256()).hex().upper()
        signer["certificateSha1"] = signer["certificate"].fingerprint(hashes.SHA1()).hex().upper()
        signer["certificateSubject"] = signer["certificate"].subject.rfc4514_string()
        signer["verified"] = True
    return parsed


def decode_length8(data: bytes, pos: int) -> tuple[int, int]:
    first = data[pos]
    if first & 0x80:
        return ((first & 0x7F) << 8) | data[pos + 1], pos + 2
    return first, pos + 1


def decode_length16(data: bytes, pos: int) -> tuple[int, int]:
    first = u16(data, pos)
    if first & 0x8000:
        return ((first & 0x7FFF) << 16) | u16(data, pos + 2), pos + 4
    return first, pos + 2


def parse_string_pool(chunk: bytes) -> list[str]:
    header = u16(chunk, 2)
    count, flags, strings_start = u32(chunk, 8), u32(chunk, 16), u32(chunk, 20)
    is_utf8 = bool(flags & 0x100)
    strings = []
    for index in range(count):
        offset = u32(chunk, header + index * 4)
        pos = strings_start + offset
        if is_utf8:
            _, pos = decode_length8(chunk, pos)
            byte_len, pos = decode_length8(chunk, pos)
            strings.append(chunk[pos:pos + byte_len].decode("utf-8", "strict"))
        else:
            char_len, pos = decode_length16(chunk, pos)
            byte_len = char_len * 2
            strings.append(chunk[pos:pos + byte_len].decode("utf-16le", "strict"))
    return strings


def parse_manifest(data: bytes) -> dict:
    if len(data) < 8 or u16(data, 0) != 0x0003 or u32(data, 4) != len(data):
        raise InspectError("AndroidManifest.xml is not a valid binary XML document.")
    pos, strings, resource_ids, result = 8, [], [], None
    min_sdk = None
    while pos < len(data):
        kind, header, size = u16(data, pos), u16(data, pos + 2), u32(data, pos + 4)
        if header < 8 or size < header or pos + size > len(data):
            raise InspectError("Malformed Android binary XML chunk.")
        chunk = data[pos:pos + size]
        if kind == 0x0001:
            strings = parse_string_pool(chunk)
        elif kind == 0x0180:
            resource_ids = [u32(chunk, header + i * 4)
                            for i in range((size - header) // 4)]
        elif kind == 0x0102 and strings:
            name_index = u32(chunk, 20)
            element = strings[name_index]
            ext = pos + 16
            attr_start, attr_size, attr_count = u16(data, ext + 8), u16(data, ext + 10), u16(data, ext + 12)
            if attr_size < 20:
                raise InspectError("Malformed Android manifest attribute size.")
            attrs = {}
            for index in range(attr_count):
                attr = ext + attr_start + index * attr_size
                attr_name_index, raw_index = u32(data, attr + 4), u32(data, attr + 8)
                name = strings[attr_name_index]
                resource_id = resource_ids[attr_name_index] if attr_name_index < len(resource_ids) else 0
                key = RESOURCE_IDS.get(resource_id, name)
                value_type, value_data = data[attr + 15], u32(data, attr + 16)
                if raw_index != 0xFFFFFFFF and raw_index < len(strings):
                    value = strings[raw_index]
                elif value_type in (0x10, 0x11):
                    value = value_data
                elif value_type == 0x03 and value_data < len(strings):
                    value = strings[value_data]
                else:
                    value = value_data
                attrs[key] = value
            if element == "manifest":
                result = attrs
            elif element == "uses-sdk":
                min_sdk = attrs.get("minSdkVersion")
        pos += size
    if result is None:
        raise InspectError("Android manifest root element was not found.")
    major, code = result.get("versionCodeMajor", 0), result.get("versionCode")
    if isinstance(code, int):
        result["versionCode"] = (int(major) << 32) | code
    result["split"] = result.get("split")
    result["minSdkVersion"] = min_sdk
    return result


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("apk", type=Path)
    parser.add_argument("--expected-package", default="com.google.android.youtube")
    parser.add_argument("--expected-version", default="20.40.45")
    parser.add_argument("--expected-version-code", type=int, default=1557278144)
    parser.add_argument("--expected-min-sdk", type=int, default=28)
    parser.add_argument("--expected-cert-sha256")
    parser.add_argument("--allow-split", action="store_true")
    args = parser.parse_args()
    apk = args.apk.resolve(strict=True)
    if not zipfile.is_zipfile(apk):
        raise InspectError("Input is not a ZIP-based APK.")
    with zipfile.ZipFile(apk) as archive:
        if "AndroidManifest.xml" not in archive.namelist():
            raise InspectError("APK lacks AndroidManifest.xml.")
        crc_error = archive.testzip()
        if crc_error:
            raise InspectError(f"APK ZIP CRC failure in {crc_error}.")
        manifest = parse_manifest(archive.read("AndroidManifest.xml"))
        library_paths = sorted(name for name in archive.namelist()
                               if name.startswith("lib/") and name.endswith(".so"))
    apk_bytes = apk.read_bytes()
    block_start, cd_offset, pairs, eocd, comment_len = find_signing_block(apk_bytes)
    schemes = {}
    for ident, name in SCHEME_IDS.items():
        if ident in pairs:
            schemes[name] = verify_scheme(apk_bytes, ident, pairs[ident],
                                          block_start, cd_offset, eocd)
    if not ("v2" in schemes or "v3" in schemes or "v3.1" in schemes):
        raise InspectError("No supported APK v2/v3 signature scheme was verified.")
    rotation_lineage = None
    if "v3.1" in schemes:
        if len(schemes["v3.1"]) != 1 or len(schemes.get("v3", [])) != 1:
            raise InspectError("Rotated APK signing expects one v3 and one v3.1 signer.")
        proof_values = [value for ident, value in schemes["v3.1"][0]["attributes"]
                        if ident == 0x3BA06F8C]
        if len(proof_values) != 1:
            raise InspectError("APK v3.1 signer does not contain one proof-of-rotation attribute.")
        rotation_lineage = verify_rotation_lineage(proof_values[0])
        if rotation_lineage[0]["certificateSha256"] != schemes["v3"][0]["certificateSha256"]:
            raise InspectError("APK rotation lineage root does not match the Android 9-12 signer.")
        if rotation_lineage[-1]["certificateSha256"] != schemes["v3.1"][0]["certificateSha256"]:
            raise InspectError("APK rotation lineage leaf does not match the Android 13+ signer.")
    abis = sorted({name.split("/", 2)[1] for name in library_paths})
    if manifest.get("package") != args.expected_package:
        raise InspectError(f"Unexpected package identity: {manifest.get('package')!r}.")
    if manifest.get("versionName") != args.expected_version:
        raise InspectError(f"Unexpected version name: {manifest.get('versionName')!r}.")
    if manifest.get("versionCode") != args.expected_version_code:
        raise InspectError(f"Unexpected version code: {manifest.get('versionCode')!r}.")
    if manifest.get("minSdkVersion") != args.expected_min_sdk:
        raise InspectError(f"Unexpected minSdkVersion: {manifest.get('minSdkVersion')!r}.")
    if manifest.get("split") and not args.allow_split:
        raise InspectError(f"This is a split APK ({manifest['split']}); do not drop required components.")
    expected_abis = {"arm64-v8a", "armeabi-v7a", "x86", "x86_64"}
    if set(abis) != expected_abis:
        raise InspectError(f"Native ABI set differs from expected universal set: {abis}.")
    digest = hashlib.sha256(apk_bytes).hexdigest().upper()
    signer_digests = sorted({signer["certificateSha256"]
                             for entries in schemes.values() for signer in entries})
    if args.expected_cert_sha256:
        expected = args.expected_cert_sha256.replace(":", "").upper()
        if len(expected) != 64 or any(c not in "0123456789ABCDEF" for c in expected):
            raise InspectError("Expected certificate SHA-256 must be exactly 64 hexadecimal characters.")
        if expected not in signer_digests:
            raise InspectError("No verified APK signing certificate matches the independent trust pin.")
        if rotation_lineage:
            lineage_digests = {item["certificateSha256"] for item in rotation_lineage}
            if set(signer_digests) != lineage_digests or rotation_lineage[0]["certificateSha256"] != expected:
                raise InspectError("APK signing certificate set does not match the pinned lineage root and verified rotation chain.")
        elif set(signer_digests) != {expected}:
            raise InspectError("Verified APK signing certificates differ from the independent trust pin.")
    report = {
        "path": str(apk), "size": apk.stat().st_size, "sha256": digest,
        "zipCrcVerified": True, "manifest": manifest, "splitApk": bool(manifest.get("split")),
        "nativeLibraries": len(library_paths), "abis": abis,
        "signatureSchemesVerified": sorted(schemes),
        "signersByScheme": {name: [{k: item[k] for k in ("certificateSha256", "certificateSha1",
                                                              "certificateSubject", "verifiedAlgorithm",
                                                              "minSdk", "maxSdk", "verified")}
                                     for item in entries] for name, entries in schemes.items()},
        "signerCertificateSha256": signer_digests,
        "verifiedRotationLineage": rotation_lineage,
        "externalGoogleTrustPinProvided": bool(args.expected_cert_sha256),
        "sourceProvenance": "APKMirror filename; owner-supplied local file (not a Google Play download)",
    }
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (InspectError, OSError, zipfile.BadZipFile, ValueError, struct.error) as exc:
        print(f"APK inspection failed: {exc}", file=sys.stderr)
        sys.exit(2)
