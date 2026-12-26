# The Bait (SRCMNT)

**890,000 coins. No owner. One thief.**

SourceMint is the coin built to be stolen by a quantum computer. 890,000 of its 1,000,000 coins sit in a contract locked by a secp256k1 key nobody has ever held. If they move, somebody forged a signature, and the alarm trips for good.

Page: https://srcmnt.xyz

> **Status: armed on Base since 26 December 2026.** Contract: [`0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d`](https://basescan.org/address/0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d). Key: Bitcoin block 981624. Every transaction: [`deployments/bait-8453.json`](deployments/bait-8453.json).

## How it works

1. **Pick a Bitcoin block before it exists.** The height is published first.
2. **Hash that block into a public key.** The contract does this itself, in its constructor. A private key is never part of it.
3. **Lock the coins.** `Bait` has no owner, admin, upgrade, pause or rescue. `arm()` starts the clock.
4. **Wait.** `claim(recipient, signature)` pays out everything to whoever can sign as that key. `isBroken()` then says `true` forever.

Any contract can read `isBroken()`. [`AlarmedVault`](src/examples/AlarmedVault.sol) is a small example that stops trusting ordinary keys when it does.

## Check the key yourself

One Python file, no packages, no code shared with the contract:

```bash
git clone https://github.com/khalidsaidi/sourcemint && cd sourcemint
python3 script/verify_key.py 981624 --contract 0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d --rpc https://mainnet.base.org
```

It fetches the block header from two explorers, checks its proof of work, rebuilds the key and compares it with the contract.

## Sepolia rehearsal

Test coins only. [`bait/rehearsal-sepolia.json`](bait/rehearsal-sepolia.json) has every address and transaction. On the page, add `?network=sepolia` to see it live.

To deploy `Bait`, add `--skip-simulation` so the node sets the gas limit. Foundry's own estimate was about five times too low on Sepolia and the first try ran out of gas.

## The fine print

- The contract is unaudited.
- The lock is permanent. Nobody can get the coins back.
- If the coins move, a classical break or a bug could be the cause, not only a quantum computer.
- If they don't move, that proves nothing. An attacker may hit richer targets first.
- No promise of value.

## SourceMint, the token

[![Ledger](https://github.com/khalidsaidi/sourcemint/actions/workflows/ledger.yml/badge.svg)](https://github.com/khalidsaidi/sourcemint/actions/workflows/ledger.yml)

**Contribution, minted.** SourceMint is an experiment in accounting for open-source
contribution on-chain: a fixed-supply ERC-20 on Base with no ICO and no token sale.
Supply enters circulation as rewards for merged contributions
([reward policy](REWARDS.md)); once distributed, the token trades freely like any
ERC-20. The accounting invariant is enforced by code: every transfer out of a
project wallet — rewards and any treasury liquidity provision alike — must be
recorded in [`rewards/ledger.json`](rewards/ledger.json) with a reason, and
[CI verifies the ledger against the chain](.github/workflows/ledger.yml) — an
unaccounted movement fails the build in public.

Website: https://srcmnt.xyz · X: https://x.com/srcmnt

Open-source ERC20 token contract built with Foundry.

## Contract
- Name: `SourceMint`
- Symbol: `SRCMNT`
- Decimals: 18
- Supply model: fixed supply minted to deployer at deployment time
- Extensions: Burnable + Permit (gasless approvals)

## Requirements
- Foundry: `forge`, `cast`

## Dev Commands
- `make fmt`
- `make test`
- `make snapshot`
- `make coverage`

## Deploy (Sepolia)
Set env vars (DO NOT COMMIT THESE):

```bash
export RPC_URL="https://sepolia.YOUR-RPC-PROVIDER.example"
export PRIVATE_KEY="0xYOUR_PRIVATE_KEY"
export ETHERSCAN_API_KEY="YOUR_ETHERSCAN_API_KEY"
export INITIAL_SUPPLY="1000000000000000000000000"
```

Deploy + verify:

```bash
make deploy-sepolia
```

Deployment artifacts:
- `deployments/11155111.json` (auto-written by the script)

## Deployments
- Base Mainnet (8453): `0x914F6b6a0DaD39A3CB932dcf4D1af885C7c08EeB` (GA)
  - Verified: https://basescan.org/address/0x914f6b6a0dad39a3cb932dcf4d1af885c7c08eeb#code
- The Bait, Base Mainnet (8453): [`0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d`](https://basescan.org/address/0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d)
- Sepolia (11155111): `0x8c2B67EA395824Cc069F5e13b1d80E6016751a4A` (testnet)

## Ledger verification coverage

`python3 script/verify_ledger.py` scans this token's `Transfer` logs from its
configured deployment block through a fixed head. Both configured RPC endpoints
must report the ledger's chain ID and agree on that head. Balances and total
supply are read using its canonical block hash. This covers delegated
`transferFrom` movements even if balances later return to their original values
and allowances are revoked. Current allowances are not evidence of missing
historical transfers.

The verifier trusts complete RPC log responses; this is an accounting check,
not an independent cryptographic receipt proof. It keeps the existing scope:
mint events and transfers out of project wallets must match the ledger.

| Environment setting | Default | Purpose |
| --- | --- | --- |
| `BASE_HISTORY_BLOCK_SPAN` | `10000` | Maximum blocks per log request |
| `BASE_HISTORY_MAX_REQUESTS` | `2048` | Shared request budget, including wire retries and state reads |
| `BASE_HISTORY_TIMEOUT` | `300` | Deadline in seconds, checked around RPC operations and retry delays |
| `BASE_HISTORY_MAX_RESPONSE_BYTES` | `8388608` | Maximum response body per request |
| `BASE_HISTORY_MAX_LOGS_PER_PAGE` | `10000` | A page at this known/suspected result cap is incomplete |
| `BASE_HISTORY_MAX_LOGS` | `100000` | Maximum retained events across accepted pages |

Set the page span and result cap to the limits of your selected provider. A
failed, malformed, capped or unfinished range returns exit 2 when no accounting
violation has been established; it never falls back to nonce sampling or skips
the failed range. An already-observed canonical unledgered movement remains
exit 1 even if a later page fails. Exit 0 requires complete matching history and
successful snapshot state checks. Pending or post-snapshot ledger transactions
are inconclusive, rather than falsely reported absent. Larger histories may
need different explicit budgets; these defaults are not provider capacity or
runtime guarantees. Existing RPC pacing and retry settings still apply.
