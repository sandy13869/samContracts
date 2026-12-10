import assert from "node:assert/strict";
import { network } from "hardhat";
import { requiredEnv } from "../lib/deployment.js";

const { ethers } = await network.create();
const nftAddress = ethers.getAddress(requiredEnv("SAM_NFT_ADDRESS"));
const escrowAddress = ethers.getAddress(requiredEnv("ESCROW_ADDRESS"));
const nft = await ethers.getContractAt("SamNFT", nftAddress);
const escrow = await ethers.getContractAt("SamPropertyEscrow", escrowAddress);

assert.equal(await escrow.nft(), nftAddress, "Escrow belongs to a different NFT collection");
const current = await nft.escrow();
if (current !== escrowAddress) {
  assert.equal(current, ethers.ZeroAddress, "NFT escrow is already configured");
  await (await nft.configureEscrow(escrowAddress)).wait();
}
assert.equal(await nft.escrow(), escrowAddress);
console.log(`Verified escrow ${escrowAddress} for NFT ${nftAddress}`);
