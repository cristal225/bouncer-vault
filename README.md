# Bouncer Vault

A bouncer for your crypto wallet. By day you send what you want. At night you get a limit, and only a friend you chose can sign you past it.

Code decides. The AI only talks.

> **Not audited. Use it on a testnet, with test ETH only.**

## Try it

You need [Foundry](https://github.com/foundry-rs/foundry).

```bash
git clone https://github.com/cristal225/bouncer-vault
cd bouncer-vault
git clone --depth 1 https://github.com/foundry-rs/forge-std lib/forge-std
forge test
```

## What is inside

- `src/BouncerVault.sol`: the contract
- `test/BouncerVault.t.sol`: 13 tests, one of them plays 5,000 random nights
- `voice.mjs`: the bouncer's replies through Claude Opus 5.6. Run `npm install` first, keep your API key on a server

## The rules

1. The night limit counts the whole night, not each payment. Midnight does not reset it.
2. A stricter limit works at once. A looser one takes 24 hours.
3. Your friend signs one exact payment, once, within 12 hours.
4. Night is 12 hours at most, so your money is always yours again in the morning.

Times are seconds after 00:00 UTC.
