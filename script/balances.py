#!/usr/bin/env python3
"""Show SourceMint balances for its project wallets, Bait and pool.

Reads the addresses from the public ledger and Bait deployment record, then
queries Base JSON-RPC at one block so every balance and total supply is a
consistent snapshot. Amounts and percentages are calculated with integers.

Run: python3 script/balances.py
Set BASE_RPC_URL to use a different Base JSON-RPC endpoint.
"""

import json
import os
import re
import sys
from pathlib import Path

if __package__:
    from .verify_ledger import SourceUnavailable, rpc_call
else:
    from verify_ledger import SourceUnavailable, rpc_call

ROOT = Path(__file__).resolve().parent.parent
LEDGER_PATH = ROOT / "rewards" / "ledger.json"
BAIT_PATH = ROOT / "deployments" / "bait-8453.json"
RPC_URL = os.environ.get("BASE_RPC_URL", "https://mainnet.base.org")
DECIMALS = 10**18
BALANCE_OF_SELECTOR = "0x70a08231"
TOTAL_SUPPLY_SELECTOR = "0x18160ddd"


def _rpc_result(method, params):
    response = rpc_call(
        {"jsonrpc": "2.0", "id": 1, "method": method, "params": params},
        endpoint=RPC_URL,
    )
    if not isinstance(response, dict) or "result" not in response:
        error = response.get("error") if isinstance(response, dict) else None
        message = error.get("message", "invalid JSON-RPC response") if isinstance(error, dict) else "invalid JSON-RPC response"
        raise SourceUnavailable(f"Base RPC {method} failed: {message}")
    return response["result"]


def _uint_result(value, label):
    if not isinstance(value, str) or re.fullmatch(r"0x[0-9a-fA-F]+", value) is None:
        raise SourceUnavailable(f"Base RPC returned an invalid {label}")
    return int(value, 16)


def _address(value, label):
    if not isinstance(value, str) or re.fullmatch(r"0x[0-9a-fA-F]{40}", value) is None:
        raise SourceUnavailable(f"{label} is not a valid EVM address")
    return value.lower()


def _load_inputs():
    try:
        ledger = json.loads(LEDGER_PATH.read_text(encoding="utf-8"))
        bait_record = json.loads(BAIT_PATH.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise SourceUnavailable(f"could not read address configuration: {exc}") from exc

    wallets = ledger.get("project_wallets")
    if not isinstance(wallets, dict) or not wallets:
        raise SourceUnavailable("ledger has no project_wallets object")
    token = _address(ledger.get("token"), "ledger token")
    rows = [(_address(address, f"ledger wallet {name}"), name) for name, address in wallets.items()]
    rows.extend([
        (_address(bait_record.get("bait"), "Bait deployment"), "Bait"),
        ("0xffd6c93bb4749830dcd55a540e6800ceabbfcfd8", "Aerodrome pool"),
    ])
    return token, rows


def _call_uint(token, data, block):
    result = _rpc_result("eth_call", [{"to": token, "data": data}, block])
    if not isinstance(result, str) or re.fullmatch(r"0x[0-9a-fA-F]{64}", result) is None:
        raise SourceUnavailable("Base RPC returned an invalid contract value")
    return int(result, 16)


def _coins(wei):
    whole, fraction = divmod(wei, DECIMALS)
    if not fraction:
        return str(whole)
    return f"{whole}.{fraction:018d}".rstrip("0")


def _percent(balance, supply):
    if supply == 0:
        return "n/a"
    # Round to two decimal places using integer arithmetic.
    hundredths = (balance * 10_000 + supply // 2) // supply
    return f"{hundredths // 100}.{hundredths % 100:02d}%"


def main():
    try:
        token, rows = _load_inputs()
        chain_id = _uint_result(_rpc_result("eth_chainId", []), "chain ID")
        if chain_id != 8453:
            raise SourceUnavailable(f"RPC endpoint is on chain {chain_id}, expected Base (8453)")
        block_number = _uint_result(_rpc_result("eth_blockNumber", []), "block number")
        block = hex(block_number)
        supply = _call_uint(token, TOTAL_SUPPLY_SELECTOR, block)
        balances = [
            (name, address, _call_uint(token, BALANCE_OF_SELECTOR + address[2:].rjust(64, "0"), block))
            for address, name in rows
        ]
        if sum(balance for _, _, balance in balances) > supply:
            raise SourceUnavailable("listed balances exceed total supply; RPC snapshot may be inconsistent")

        print(f"SRCMNT balances at Base block {block_number}")
        print(f"{'Account':<20} {'Address':<42} {'Balance':>24} {'Supply':>9}")
        for name, address, balance in balances:
            print(f"{name:<20} {address:<42} {_coins(balance):>24} {_percent(balance, supply):>9}")
        print(f"{'Total supply':<20} {'':<42} {_coins(supply):>24}")
        return 0
    except (SourceUnavailable, ValueError) as exc:
        print(f"Could not read SRCMNT balances: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
