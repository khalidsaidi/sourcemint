#!/usr/bin/env python3
"""Rebuild the bait key from a Bitcoin block. Standard library only; shares no code with Bait.sol.

    python3 script/verify_key.py 981615
    python3 script/verify_key.py 981615 --contract 0x... --rpc https://...
    python3 script/verify_key.py --hash <block hash>          (offline)

The block header is fetched from two explorers, hashed here, and checked against its own
proof of work, so a wrong hash from an explorer does not get through unnoticed.
"""
import argparse, hashlib, json, sys, urllib.request

P = 2**256 - 2**32 - 977
DOMAIN = b"SourceMint.Bait.v1"
EXPLORERS = ("https://mempool.space/api", "https://blockstream.info/api")


def keccak256(data: bytes) -> bytes:
    mask = (1 << 64) - 1
    rol = lambda v, n: ((v << n) | (v >> (64 - n))) & mask if n else v
    a = [[0] * 5 for _ in range(5)]
    rate = 136
    data += b"\x01" + b"\x00" * (rate - 1 - len(data) % rate)
    data = data[:-1] + bytes([data[-1] | 0x80])
    for off in range(0, len(data), rate):
        for i in range(rate // 8):
            a[i % 5][i // 5] ^= int.from_bytes(data[off + 8 * i:off + 8 * i + 8], "little")
        lfsr = 1
        for _ in range(24):
            c = [a[x][0] ^ a[x][1] ^ a[x][2] ^ a[x][3] ^ a[x][4] for x in range(5)]
            d = [c[(x - 1) % 5] ^ rol(c[(x + 1) % 5], 1) for x in range(5)]
            a = [[a[x][y] ^ d[x] for y in range(5)] for x in range(5)]
            x, y, cur = 1, 0, a[1][0]
            for t in range(24):
                x, y = y, (2 * x + 3 * y) % 5
                cur, a[x][y] = a[x][y], rol(cur, ((t + 1) * (t + 2) // 2) % 64)
            for y in range(5):
                row = [a[x][y] for x in range(5)]
                for x in range(5):
                    a[x][y] = row[x] ^ (~row[(x + 1) % 5] & mask & row[(x + 2) % 5])
            for j in range(7):
                if lfsr & 1:
                    a[0][0] ^= 1 << ((1 << j) - 1)
                lfsr = (lfsr << 1) ^ (0x171 if lfsr & 0x80 else 0)
    return b"".join(a[i % 5][i // 5].to_bytes(8, "little") for i in range(4))


def derive(seed: bytes):
    domain = keccak256(DOMAIN)
    counter = 0
    while True:
        x = int.from_bytes(keccak256(domain + seed + counter.to_bytes(32, "big")), "big")
        if x < P:
            rhs = (pow(x, 3, P) + 7) % P
            y = pow(rhs, (P + 1) // 4, P)
            if y * y % P == rhs:
                return counter, x, y if y % 2 == 0 else P - y
        counter += 1


def get(url: str) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": "bait-key-verifier"})
    return urllib.request.urlopen(req, timeout=20).read().decode().strip()


def block_hash(height: int) -> str:
    seen = set()
    for api in EXPLORERS:
        claimed = get(f"{api}/block-height/{height}")
        header = bytes.fromhex(get(f"{api}/block/{claimed}/header"))
        actual = hashlib.sha256(hashlib.sha256(header).digest()).digest()[::-1].hex()
        bits = int.from_bytes(header[72:76], "little")
        target = (bits & 0x7FFFFF) << (8 * ((bits >> 24) - 3))
        if len(header) != 80 or actual != claimed or int(actual, 16) > target:
            sys.exit(f"FAIL: {api} served a header that does not match its hash or proof of work")
        print(f"{api:34} {actual}")
        seen.add(actual)
    if len(seen) != 1:
        sys.exit("FAIL: explorers disagree")
    return seen.pop()


def call(rpc: str, to: str, signature: str) -> int:
    body = {"jsonrpc": "2.0", "id": 1, "method": "eth_call",
            "params": [{"to": to, "data": "0x" + keccak256(signature.encode())[:4].hex()}, "latest"]}
    req = urllib.request.Request(rpc, json.dumps(body).encode(),
                                 {"Content-Type": "application/json", "User-Agent": "bait-key-verifier"})
    return int(json.load(urllib.request.urlopen(req, timeout=20))["result"], 16)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("height", type=int, nargs="?")
    ap.add_argument("--hash", help="use this block hash instead of fetching one")
    ap.add_argument("--contract", help="compare against a deployed Bait")
    ap.add_argument("--rpc")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()
    if (args.height is None) == (args.hash is None):
        ap.error("give a height or --hash, not both")
    if args.contract and not args.rpc:
        ap.error("--contract needs --rpc")

    seed = (args.hash or block_hash(args.height)).removeprefix("0x")
    if len(seed) != 64:
        ap.error("a block hash is 32 bytes")
    counter, x, y = derive(bytes.fromhex(seed))
    address = "0x" + keccak256(x.to_bytes(32, "big") + y.to_bytes(32, "big"))[12:].hex()

    if args.json:
        print(json.dumps({"seed": "0x" + seed, "counter": counter, "x": f"0x{x:064x}",
                          "y": f"0x{y:064x}", "address": address}))
    else:
        print(f"seed     0x{seed}\ncounter  {counter}\nx        0x{x:064x}\ny        0x{y:064x}\naddress  {address}")

    if args.contract:
        want = {"seed()": int(seed, 16), "keyCounter()": counter, "keyX()": x, "keyY()": y,
                "baitAddress()": int(address, 16)}
        if args.height is not None:
            want["bitcoinHeight()"] = args.height
        for sig, value in want.items():
            if call(args.rpc, args.contract, sig) != value:
                sys.exit(f"FAIL: contract {sig} does not match")
        print("MATCH: the contract holds exactly this key")


if __name__ == "__main__":
    main()
