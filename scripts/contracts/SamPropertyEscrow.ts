import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/escrow/SamPropertyEscrow.sol:SamPropertyEscrow", [
  requiredEnv("SAM_COIN_ADDRESS"),
  requiredEnv("SAM_NFT_ADDRESS"),
  requiredEnv("WALLET_FACTORY_ADDRESS"),
  requiredEnv("BUYER_FACTORY_ADDRESS"),
  requiredEnv("SETTLEMENT_AGENT_ADDRESS"),
]);
