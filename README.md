# The Bait (SRCMNT)

**890,000 coins. No owner. One thief.**

SourceMint is the coin built to be stolen by a quantum computer. 890,000 of its 1,000,000 coins are meant for a contract locked by a secp256k1 key nobody has ever held. If they move, somebody forged a signature, and the alarm trips for good.

Page: https://khalidsaidi.github.io/sourcemint/

> **Status: not armed.** The contract is not on Base mainnet yet and no coins are locked.

## How it works

1. **Pick a Bitcoin block before it exists.** The height is published first.
2. **Hash that block into a public key.** The contract does this itself, in its constructor. A private key is never part of it.
3. **Lock the coins.** `Bait` has no owner, admin, upgrade, pause or rescue. `arm()` starts the clock.
4. **Wait.** `claim(recipient, signature)` pays out everything to whoever can sign as that key. `isBroken()` then says `true` forever.

Any contract can read `isBroken()`. [`AlarmedVault`](src/examples/AlarmedVault.sol) is a small example that stops trusting ordinary keys when it does.

## Check the key yourself

One Python file, no packages, no code shared with the contract:

```bash
python3 script/verify_key.py <bitcoin height> --contract <bait address> --rpc <rpc url>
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

## The token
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

## Deployments
- Base Mainnet (8453): `0x914F6b6a0DaD39A3CB932dcf4D1af885C7c08EeB` (GA)
  - Verified: https://basescan.org/address/0x914f6b6a0dad39a3cb932dcf4d1af885c7c08eeb#code
- Sepolia (11155111): `0x8c2B67EA395824Cc069F5e13b1d80E6016751a4A` (testnet)
