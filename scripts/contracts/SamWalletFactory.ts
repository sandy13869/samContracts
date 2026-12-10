import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/registry/SamWalletFactory.sol:SamWalletFactory", [
  requiredEnv("REGISTRY_ADDRESS"),
  requiredEnv("WALLET_IMPLEMENTATION_ADDRESS"),
  requiredEnv("SAM_NFT_ADDRESS"),
]);
