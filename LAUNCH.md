# Launch

The 890,000 coins are the project treasury, so CI turns red if they move without a ledger entry.

1. Publish a future Bitcoin height, before that block is mined.
2. Deploy `Bait` to Base from that block's hash. Check it with `script/verify_key.py`.
3. The maintainer sends the 890,000 SRCMNT. This cannot be undone.
4. Add the transfer to `rewards/ledger.json` with its reason, straight away.
5. Call `arm()`, set the address in `docs/config.js`, update the treasury figures on `/about` and in the whitepaper, then `make deploy`.

The rewards wallet is separate and is not touched.

# Launch thread

Post only after the mainnet bait is armed and the page says STILL HERE. Attach `docs/assets/share.png` to post 1.

**1**

> I built a coin to be stolen by a quantum computer.
>
> 890,000 of its 1,000,000 coins sit behind a key nobody has ever held. Not even me.
>
> Come and take it.
>
> https://srcmnt.xyz

**2**

> The key was hashed from a Bitcoin block I named before it was mined. There is a public half. There was never a private half.
>
> It's the same kind of key that guards Bitcoin wallets. The public quantum record is 15 bits. This one is 256.
>
> Rebuild it yourself: one Python file.

**3**

> If the coins ever move, the page goes black and isBroken() says true, forever, for any contract that wants to listen.
>
> If they don't move, that proves nothing. A real thief may have richer targets.
>
> Unaudited. Permanent. No promise of value. Still here.
