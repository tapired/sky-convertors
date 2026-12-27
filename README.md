# Sky Convertors

Yearn V3 tokenized strategies that convert a vault's stablecoin into another Sky stablecoin at 1:1 through Sky's Lite PSM, then deposit it into an ERC4626 vault of that token. Yearn uses `USDCToUSDS` to earn USDS yield for its USDC vaults through yvUSDS-1 (see [Mainnet deployments](#mainnet-deployments)).

## Strategies

| Contract | Asset | Target vault asset | Deposit path | Withdraw path |
|---|---|---|---|---|
| `USDCToUSDS` | USDC | USDS | PSM `sellGem` (USDC → USDS) | PSM `buyGem` (USDS → USDC) |
| `USDCToSUSDS` | USDC | USDS (sUSDS) | as `USDCToUSDS`, with the sUSDS referral `deposit` | as `USDCToUSDS` |
| `USDSToUSDC` | USDS | USDC | PSM `buyGem` | PSM `sellGem` |
| `DAIToUSDC` | DAI | USDC | DAI-USDS exchanger, then PSM `buyGem` | PSM `sellGem`, then the exchanger back to DAI |

- The target vault is a constructor argument (`VAULT`), and the constructor checks its asset.
- `USDCToSUSDS` only overrides the vault deposit, calling `deposit(assets, receiver, referralCode)`. `referralCode` starts at 224, and management can change it with `setReferralCode`.
- `USDSToUSDCFactory.newStrategy(vault)` deploys one `USDSToUSDC` per USDC vault and names it `USDS to <vault name> Convertor`.
  - It sets the factory's fee recipient, keeper and emergency admin on the strategy, and makes the factory's `management` the pending management.
  - `setAddresses` (management only) changes those defaults.
  - This repo has no record of a factory deployment.

## How it works

**Deposits**
- `_deployFunds` swaps through the Lite PSM wrapper, reverts with `psm fee` if the swap isn't 1:1, and then deposits everything loose into the target vault.
- `availableDepositLimit` is 0 unless the depositor may deposit. `BaseHealthCheck` starts with `open == false`, so management calls `setAllowed(allocatorVault, true)`, or `setOpen(true)`.
- The limit is also capped by the target vault's `maxDeposit`, and it is 0 while the PSM's `tin` or `tout` is non-zero.
- Each strategy allows itself in its constructor, so `report()` can redeploy loose asset. `report()` checks `availableDepositLimit(address(this))`, and skips the redeploy once the strategy is shut down.

**Withdrawals**
- `_freeFunds` redeems the target vault shares it needs, then swaps back through the PSM.
- `availableWithdrawLimit` is the loose asset and intermediate tokens, plus what the target vault lets the strategy redeem now (`maxRedeem`), all at 1:1.
- Withdrawals don't check the PSM fee. The withdrawer pays it and receives that much less. `USDCToUSDS` sizes its `buyGem` so that its USDS also covers `tout`.

**Accounting**
- USDC, USDS and DAI are valued 1:1, with `SCALE = 1e12` between 6 and 18 decimals.
- The strategies run on Tokenized Strategy `3.0.4`, which books yield only in `report()`. Until then, `totalAssets()` only moves with deposits and withdrawals.
- `report()` redeploys loose asset, then counts the loose asset, plus loose intermediate tokens, plus the target vault shares at `convertToAssets`.
- The keeper calls `report()` first. Then the allocator vault books the yield with its own `process_report`.
- The `BaseHealthCheck` limits apply to `report()`: the loss limit is 0 and the profit limit is 100%. So a loss in the target vault doesn't show in `totalAssets()` until management reports it with `setDoHealthCheck(false)`.
- `tendTrigger` is always false.

**Management and emergency**
- `manualRedeem(shares)` redeems target vault shares and keeps the proceeds loose.
- `manualPsmSwap(gemAmount)` swaps loose tokens through the PSM wrapper:
  - `USDCToUSDS` buys USDC with USDS;
  - `USDSToUSDC` and `DAIToUSDC` sell USDC for USDS.
- `shutdownStrategy()` and then `emergencyWithdraw(amount)` (emergency admin or management) free up to what the target vault lets the strategy redeem now.

## Mainnet addresses

These protocol addresses are hardcoded constants in the strategies.

- USDC: `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`
- DAI: `0x6B175474E89094C44Da98b954EedeAC495271d0F`
- USDS: `0xdC035D45d973E3EC169d2276DDab16f1e407384F`
- DAI-USDS exchanger: `0x3225737a9Bbb6473CB4a45b7244ACa2BeFdB276A`
- Lite PSM, read for `tin` and `tout`: `0xf6e72Db5454dd049d0788e411b06CfAF16853042`
- Lite PSM wrapper: `0xA188EEC8F81263234dA3622A406892F3D630f98c`

## Mainnet deployments

These are all `USDCToUSDS` into yvUSDS-1 (`0x182863131F9a4630fF9E27830d945B1413e347E8`), named `USDC to yvUSDS-1 Depositor`. They were deployed with `script/Deploy.s.sol` from commit `36e09b3`, on Tokenized Strategy `3.1.0`. The current script deploys their `3.0.4` replacements, with the same setup.

| Allocator vault | Strategy |
|---|---|
| yvUSD `0x696d02Db93291651ED510704c9b286841d506987` | `0x31c92Fe1DEF31e0a280f5a1BB7b30b4BB4B072A0` |
| yvUSDC-1 `0xBe53A109B494E5c9f97b9Cd39Fe969BE68BF6204` | `0xcb1Eb72F2a27E9EAD2e2Fb3F0AAC7E4Ee39F2EeB` |
| yvFlexUSDC `0x863687e4E9751b57F38b4B0ebA04744C72d0f7B8` | `0x3bf60b6Cd2a0d5543Fbb680a287E204B49B3544b` |
| yvFlexCapUSDC `0x9A0a81c331f34825baeBb180832A659a6Aa5F38C` | `0x89C5B5b72Bf405f70F1369B7e801bC5555f4a797` |
| yvFlexInfiniFiUSDC `0x495A949d8b37AcCC28607CaFd02Cb600d9D90bfe` | `0xf57cC63fcFE95c4063bd15110bD581846a43479D` |

All five share this setup:
- Roles:
  - management: SMS `0x16388463d60FFE0661Cf7F1f31a7D658aC790ff7`;
  - keeper: yHaaS `0x604e586F17cE106B64185A7a0d2c1Da5bAce711E`;
  - emergency admin: SAMS `0xe5e2Baf96198c56380dDD5E992D7d1ADa0e989c0`;
  - fee recipient: accountant `0x5A74Cb32D36f2f517DB6f7b0A0591e09b22cDE69`.
- The performance fee and `profitMaxUnlockTime` are 0, because the allocator vault charges fees and unlocks profit.
- Deposits are closed, with the allocator vault allowed.
- APR: for these strategies, the central APR oracle `0x1981AD9F44F2EA9aDd2dC4AD7D075c102C70aF92` uses `0xf98b83F3eFEbd031D673953C7125451686fAeF34`. That oracle is remapped to yvUSDS-1, so it returns yvUSDS-1's APR after its fee.
- Reports: CommonReportTrigger `0xf8dF17a35c88AbB25e83C92f9D293B4368b9D52D` uses the custom 3-day trigger `0xb9F57B62Cbe9463da16E5b75e3B809321a0eA871`.

`0x7aa20ba54988d2a51046f35d261006fbf2dc56b1` is left over from a run interrupted on 2026-12-01. The deployer still manages it, and it was never added to yvFlexCapUSDC, the vault it was deployed for.

## Deploying

`script/Deploy.s.sol` deploys a `USDCToUSDS` for each vault in its list and configures it in the same run:
- `setAllowed(vault)`, fee 0 and unlock 0;
- fee recipient, keeper and emergency admin;
- the yvUSDS-1 remapping, the APR oracle and the report trigger;
- the SMS as pending management.

It signs with `DEPLOYER_PRIVATE_KEY` from `.env`, which must belong to `0x420ACF637D662b80cca8bEfb327AA24039E7e0Fa`. The command is at the top of the script.

After the run, the SMS calls `acceptManagement()` on each strategy, and the allocator vault adds the strategy with a max debt.

## Known edges

- If the target vault's share price hasn't moved since the last report, `convertToAssets` rounding can value the position 1 unit below `totalAssets`. Then `report()` reverts with `healthCheck`. To clear it, call `setDoHealthCheck(false)` and `report()` in one transaction.
- For the same reason, a full exit from the allocator vault can leave 1 unit of debt behind.
- Yield since the last `report()` stays in the strategy when the money leaves. Before emptying a strategy, call `report()`, then the allocator vault's `process_report`, and only then move the debt.
- If most of the money left without a report, that yield can be more than the 100% profit limit allows. Then `report()` also reverts with `healthCheck`.

## Build and test

```sh
forge build
ETH_RPC_URL=<mainnet-rpc> forge test -vv
```

`make test` does the same with `ETH_RPC_URL` from `.env`.

Tests run only against a live mainnet fork. They use the real tokens, PSM, wrapper and exchanger, and the Tokenized Strategy `3.0.4` implementation at `0xD377919FA87120584B21279a491F82D5265A139c`. Their target vaults:
- `USDCToUSDS` and `USDCToSUSDS` deposit into sUSDS.
- `USDSToUSDC` and `DAIToUSDC` deposit into yvUSD.

The tests cover:
- fuzzed deposits and withdrawals;
- the PSM fee gate on deposits;
- profit booked only by `report()`;
- shutdown and emergency withdrawals;
- the manual functions;
- the sUSDS referral;
- the factory.

`src/periphery/StrategyAprOracle.sol` is the template's example oracle and returns a flat 10%. The deployments use the oracles listed above instead.
