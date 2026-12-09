import assert from "node:assert/strict";
import { createHash, generateKeyPairSync, sign } from "node:crypto";
import { network } from "hardhat";

const { ethers, networkConfig } = await network.create();
assert.equal(networkConfig.type, "edr-simulated", "Run this demo on a simulated network");
const [seller, buyerKey, settlementAgent, sponsor, bundler] = await ethers.getSigners();

async function deploy(name: string, args: unknown[] = []) {
  const contract = await ethers.deployContract(name, args);
  await contract.waitForDeployment();
  return contract;
}

const entryPoint = await deploy("LocalEntryPoint");
const registry = await deploy("SamWalletRegistry");
const implementation = await deploy("SamWallet");
const nft = await deploy("SamNFT", [seller.address]);
const coin = await deploy("SamCoin", [seller.address, ethers.parseEther("1000000")]);
const wallets = await deploy("SamWalletFactory", [registry, implementation, nft]);
const buyers = await deploy("SamBuyerFactory", [entryPoint]);
const escrow = await deploy("SamPropertyEscrow", [coin, nft, wallets, buyers, settlementAgent.address]);
const paymaster = await deploy("SamPurchasePaymaster", [
  entryPoint, escrow, sponsor.address, ethers.parseEther("0.1"),
]);

await (await nft.configureEscrow(escrow)).wait();
await (await paymaster.deposit({ value: ethers.parseEther("1") })).wait();

async function createBuyer(signer: string) {
  const receipt = await (await buyers.createAccount(signer)).wait();
  for (const log of receipt.logs) {
    const event = buyers.interface.parseLog(log);
    if (event?.name === "AccountCreated") {
      return ethers.getContractAt("SamBuyerAccount", event.args.account);
    }
  }
  throw new Error("Buyer account creation event missing");
}

const buyer = await createBuyer(buyerKey.address);
const price = ethers.parseEther("1000");

async function listProperty(tokenId: bigint, buyerAddress: string, duration: number) {
  await (await nft.safeMint(seller.address, `ipfs://example/${tokenId}.json`)).wait();
  await (await coin.transfer(buyerAddress, price)).wait();
  const block = await ethers.provider.getBlock("latest");
  assert(block);
  const deadline = block.timestamp + duration;
  const saleId = await escrow.nextSaleId();
  await (await escrow.list(tokenId, buyerAddress, price, deadline)).wait();
  return { saleId, deadline };
}

async function sponsoredPurchase(
  account: typeof buyer,
  saleId: bigint,
  deadline: number,
  signBuyer: (hash: string) => Promise<string>,
) {
  const op = {
    sender: await account.getAddress(),
    nonce: await account.getNonce(),
    initCode: "0x",
    callData: account.interface.encodeFunctionData("purchase", [await escrow.getAddress(), saleId, price]),
    callGasLimit: 350_000n,
    verificationGasLimit: 700_000n,
    preVerificationGas: 80_000n,
    maxFeePerGas: ethers.parseUnits("5", "gwei"),
    maxPriorityFeePerGas: ethers.parseUnits("1", "gwei"),
    paymasterAndData: "0x",
    signature: "0x",
  };
  const permitHash = await paymaster.sponsorshipHash(op, deadline);
  const permit = await sponsor.signMessage(ethers.getBytes(permitHash));
  op.paymasterAndData = ethers.solidityPacked(
    ["address", "uint48", "bytes"], [await paymaster.getAddress(), deadline, permit],
  );
  op.signature = await signBuyer(await entryPoint.getUserOpHash(op));
  const depositBefore = await paymaster.getDeposit();
  const handleOps = entryPoint.connect(bundler).getFunction("handleOps");
  await assert.rejects(handleOps.staticCall([{ ...op, signature: "0x" }], bundler.address));
  await (await handleOps([op], bundler.address)).wait();
  assert.equal((await escrow.sales(saleId)).status, 2n);
  assert(await paymaster.getDeposit() < depositBefore);
  assert.equal(await ethers.provider.getBalance(op.sender), 0n);
  assert.equal(await coin.allowance(op.sender, escrow), 0n);
}

const first = await listProperty(1n, await buyer.getAddress(), 3600);
const propertyWallet = await wallets.walletOf(1);
await (await wallets.createWallet(1)).wait();
await (await coin.transfer(propertyWallet, ethers.parseEther("100"))).wait();

await assert.rejects(nft.transferFrom.staticCall(seller.address, buyer, 1));
await sponsoredPurchase(buyer, first.saleId, first.deadline,
  (hash) => buyerKey.signMessage(ethers.getBytes(hash)));
await assert.rejects(escrow.settle.staticCall(first.saleId));
await assert.rejects(escrow.cancel.staticCall(first.saleId));

const sellerBalance = await coin.balanceOf(seller.address);
await (await escrow.connect(settlementAgent).getFunction("settle")(first.saleId)).wait();
assert.equal(await coin.balanceOf(seller.address), sellerBalance + price);
assert.equal(await nft.ownerOf(1), await buyer.getAddress());
assert.equal(await wallets.walletOf(1), propertyWallet);
assert.equal(await coin.balanceOf(escrow), 0n);

const wallet = await ethers.getContractAt("SamWallet", propertyWallet);
const transfer = coin.interface.encodeFunctionData("transfer", [buyerKey.address, ethers.parseEther("10")]);
const walletCall = wallet.interface.encodeFunctionData("execute", [await coin.getAddress(), 0, transfer, 0]);
await assert.rejects(wallet.execute.staticCall(coin, 0, transfer, 0));
await (await buyer.connect(buyerKey).getFunction("execute")(propertyWallet, 0, walletCall)).wait();
assert.equal(await coin.balanceOf(propertyWallet), ethers.parseEther("90"));
assert.equal(await coin.balanceOf(buyerKey.address), ethers.parseEther("10"));

// Generate a WebAuthn-compatible assertion locally to exercise the passkey path.
const { publicKey, privateKey } = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const key = publicKey.export({ format: "jwk" });
assert(key.x && key.y);
const rpIdHash = createHash("sha256").update("localhost").digest();
const passkey = await deploy("SamPasskey", [
  Buffer.from(key.x, "base64url"), Buffer.from(key.y, "base64url"), rpIdHash,
]);
const passkeyBuyer = await createBuyer(await passkey.getAddress());
const second = await listProperty(2n, await passkeyBuyer.getAddress(), 300);

await sponsoredPurchase(passkeyBuyer, second.saleId, second.deadline, async (hash) => {
  const challenge = Buffer.from(ethers.getBytes(ethers.hashMessage(ethers.getBytes(hash))));
  const clientData = JSON.stringify({
    type: "webauthn.get",
    challenge: challenge.toString("base64url"),
    origin: "https://localhost",
  });
  const authData = Buffer.concat([rpIdHash, Buffer.from([0x05, 0, 0, 0, 0])]);
  const clientHash = createHash("sha256").update(clientData).digest();
  const signature = sign("sha256", Buffer.concat([authData, clientHash]), {
    key: privateKey, dsaEncoding: "ieee-p1363",
  });
  const order = 0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551n;
  const s = BigInt(ethers.hexlify(signature.subarray(32)));
  return ethers.AbiCoder.defaultAbiCoder().encode(
    ["bytes32", "bytes32", "uint256", "uint256", "bytes", "string"],
    [signature.subarray(0, 32), ethers.toBeHex(s > order / 2n ? order - s : s, 32),
      clientData.indexOf('"challenge"'), clientData.indexOf('"type"'), authData, clientData],
  );
});

await ethers.provider.send("evm_setNextBlockTimestamp", [second.deadline]);
await (await escrow.connect(bundler).getFunction("cancel")(second.saleId)).wait();
assert.equal(await coin.balanceOf(passkeyBuyer), price);
assert.equal(await coin.balanceOf(escrow), 0n);
assert.equal(await nft.ownerOf(2), seller.address);

console.log({
  entryPoint: await entryPoint.getAddress(),
  escrow: await escrow.getAddress(),
  paymaster: await paymaster.getAddress(),
  propertyWallet,
  buyer: await buyer.getAddress(),
  results: "Wallet purchase settled, passkey purchase refunded, and wallet control transferred.",
});
