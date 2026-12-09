# samWallet

A property purchase flow using `samCoin` (SAM), a buyer smart account,
authorized escrow settlement, and an ERC-6551 property wallet.

## Contracts

```text
contracts/
├── account/
│   ├── LocalEntryPoint.sol       # Upstream ERC-4337 v0.6 EntryPoint for the demo
│   ├── SamBuyerAccount.sol       # Buyer account with wallet or ERC-1271 authentication
│   ├── SamBuyerFactory.sol       # Deploys and registers buyer accounts
│   ├── SamPasskey.sol            # WebAuthn P-256 ERC-1271 signer
│   └── SamPurchasePaymaster.sol  # Sponsors individually approved purchase operations
├── escrow/
│   └── SamPropertyEscrow.sol    # Lists, holds payment, settles or refunds
├── registry/
│   ├── SamWalletFactory.sol   # Creates and resolves NFT-bound wallets
│   └── SamWalletRegistry.sol  # Standard ERC-6551 registry artifact
├── tokens/
│   ├── SamCoin.sol            # Mintable/burnable ERC-20 (samCoin / SAM)
│   └── SamNFT.sol             # ERC-721 that controls each wallet
└── wallet/
    └── SamWallet.sol          # ERC-6551 account implementation
```

The existing example `contracts/counts.sol` is independent of this system.

## Purchase and settlement

1. The seller lists a property NFT for a registered buyer account at a fixed SAM price and deadline.
2. The buyer authorizes a `purchase(escrow, saleId, price)` UserOperation. The funded paymaster covers gas after verifying a sponsor signature for that operation. The account approves the exact SAM amount, funds escrow, then clears the allowance.
3. The settlement agent can settle before the deadline. Settlement atomically pays the seller, transfers the property NFT, and creates or resolves its deterministic property wallet. The seller can cancel an unfunded listing early. Once the deadline arrives, anyone can cancel and any escrowed SAM goes back to the buyer account.
4. The buyer account now controls the existing property wallet through NFT ownership. Rent and reserves can be deposited directly into the wallet. It can hold SAM, ETH, and other tokens. Wallet execution supports `CALL` only.

The NFT admin configures the escrow once. Property transfers are restricted to that escrow. The seller controls the property wallet until settlement. Its existing balances and external token approvals can change independently of the sale, so the sale terms cover the NFT and do not guarantee any wallet balance or revoke existing third-party permissions.

## Run locally

```bash
npm install
npm run compile
npm run deploy
```

The script runs only on a simulated Hardhat network. It submits a wallet-signed purchase and a WebAuthn-signed purchase through the local EntryPoint and paymaster. It checks restricted transfers, authorized settlement, property wallet control, and an expired sale refund. The WebAuthn case uses a software-generated assertion.

## Integrating a buyer

- Create the buyer account with a wallet address or with a `SamPasskey` deployed for the buyer's credential public key and SHA-256 RP ID hash. Accounts have a fixed signer.
- Predeploy the buyer account and give it SAM for the purchase. Use a v0.6-compatible EntryPoint and bundler. The sponsor service should verify factory registration and the sale terms before signing the `sponsorshipHash` with `personal_sign`. Pack the paymaster address, six-byte expiry, and 65-byte sponsor signature into `paymasterAndData`.
- After setting `paymasterAndData`, the wallet signs the EntryPoint UserOperation hash with `personal_sign`. For a passkey, use the 32-byte Ethereum signed-message digest of that hash as the WebAuthn challenge. Require user verification and encode the assertion fields as in the demo. Passkey registration and browser ceremonies belong in the client.
- For a live network, configure the wallet factory with the canonical ERC-6551 registry and the buyer factory and paymaster with the same compatible EntryPoint. Use a funded paymaster and separate sponsor and settlement keys.

## Security note

Local checks cover contract behavior. Live bundler integration and an independent contract audit remain unverified.
