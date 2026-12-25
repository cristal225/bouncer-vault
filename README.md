# Bouncer Vault

A bouncer for your crypto wallet. By day you send what you want. At night you get a limit, and only a friend you chose can sign you past it.

Built for BNB Smart Chain (BSC). Code decides. The AI only talks.

> **Not audited. Use it on the BSC testnet, with tBNB only.**

## Try it

You need [Foundry](https://github.com/foundry-rs/foundry).

```bash
git clone https://github.com/cristal225/bouncer-vault
cd bouncer-vault
git clone --depth 1 https://github.com/foundry-rs/forge-std lib/forge-std
forge test
```

## Deploy to BSC testnet

Chain ID 97. Get tBNB from the [faucet](https://www.bnbchain.org/en/testnet-faucet). `FRIEND` is your friend's address. The limit below is 0.01 tBNB, night is 21:00 to 05:00 UTC.

```bash
export BSC_TESTNET_RPC=https://data-seed-prebsc-1-s1.bnbchain.org:8545
cast wallet import me --interactive
forge create src/BouncerVault.sol:BouncerVault \
  --rpc-url $BSC_TESTNET_RPC --account me --broadcast \
  --value 0.05ether \
  --constructor-args $FRIEND 10000000000000000 75600 18000
```

`ether` is only a unit name here. On BSC it means BNB.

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
