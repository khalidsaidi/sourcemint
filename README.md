# The Bait (SRCMNT)

[![890,000 coins. No owner. One thief. The coin built to be stolen by a quantum computer.](docs/assets/share.png)](https://srcmnt.xyz)

SourceMint is the coin built to be stolen by a quantum computer. 890,000 of its 1,000,000 coins sit in a contract locked by a secp256k1 key nobody has ever held. If they move, somebody forged a signature, and the alarm trips for good.

Live page: https://srcmnt.xyz · X: https://x.com/srcmnt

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

SRCMNT is a fixed-supply ERC-20 on Base: 1,000,000 coins, minted once, no owner, no ICO, no token sale.

| Coins | Allocation |
| --- | --- |
| 890,000 | Locked for good in the Bait |
| 100,000 | Set aside to reward merged contributions ([policy](REWARDS.md)) |
| 10,000 | Public ETH/SRCMNT pool on Aerodrome |

Every transfer out of a project wallet is listed with its reason in [`rewards/ledger.json`](rewards/ledger.json), and [CI checks that list against the chain](.github/workflows/ledger.yml). A missing entry fails the build in public. [Check it in your browser](https://srcmnt.xyz/verify.html), or read [how it works](docs/verification.md).

To see the current on-chain balances of the project wallets, Bait and Aerodrome pool, run `python3 script/balances.py` (set `BASE_RPC_URL` to use a different Base RPC endpoint).

## Contracts

| Contract | Network | Address |
| --- | --- | --- |
| SourceMint | Base | [`0x914F6b6a0DaD39A3CB932dcf4D1af885C7c08EeB`](https://basescan.org/address/0x914F6b6a0DaD39A3CB932dcf4D1af885C7c08EeB#code) |
| The Bait | Base | [`0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d`](https://basescan.org/address/0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d#code) |
| SourceMint | Sepolia (test) | [`0x8c2B67EA395824Cc069F5e13b1d80E6016751a4A`](https://sepolia.etherscan.io/address/0x8c2B67EA395824Cc069F5e13b1d80E6016751a4A#code) |

## Requirements
- Foundry: `forge`, `cast`

## Dev Commands
- `make fmt`
- `make test`
- `make snapshot`
- `make coverage`

## Deploy the token (Sepolia)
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

## Contributing

Merged contributions can earn SRCMNT. Start with [CONTRIBUTING.md](CONTRIBUTING.md).
