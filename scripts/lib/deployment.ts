import assert from "node:assert/strict";
import hre, { network } from "hardhat";

export function requiredEnv(name: string): string {
  const value = process.env[name]?.trim();
  if (!value) throw new Error(`Set ${name} before running this script`);
  return value;
}

export async function deployOrVerify(contract: string, args: string[] = []) {
  const { ethers, networkName } = await network.create();
  const factory = await ethers.getContractFactory(contract);
  const expected = await factory.getDeployTransaction(...args);
  let hash = process.env.VERIFY_DEPLOYMENT_TX?.trim();

  if (!hash) {
    const instance = await factory.deploy(...args);
    const tx = instance.deploymentTransaction();
    assert(tx, "Deployment transaction missing");
    hash = tx.hash;
    console.log(`Deployment transaction: ${hash}`);
    await instance.waitForDeployment();
  }

  const [tx, receipt] = await Promise.all([
    ethers.provider.getTransaction(hash),
    ethers.provider.getTransactionReceipt(hash),
  ]);
  assert(tx && receipt?.status === 1 && receipt.contractAddress, "Successful creation receipt missing on this network");
  assert.equal(tx.to, null, "Transaction must be a direct contract deployment");
  assert(tx.data === expected.data, "Creation bytecode or constructor arguments differ from the local build");
  const address = receipt.contractAddress;
  assert.notEqual(await ethers.provider.getCode(address), "0x", "No deployed code at the receipt address");
  console.log(`Verified ${contract} at ${address} on ${networkName}`);
  console.log(`Transaction: ${hash}`);
  if (networkName !== "localhost" && (await ethers.provider.getNetwork()).chainId !== 31337n) {
    const profile = hre.globalOptions.buildProfile ?? "default";
    const verifyArgs = args.map((arg) => JSON.stringify(arg)).join(" ");
    console.log(`Explorer command: npx hardhat verify etherscan --network ${networkName} --build-profile ${profile} --contract "${contract}" ${address}${verifyArgs ? " " + verifyArgs : ""}`);
  }
}
