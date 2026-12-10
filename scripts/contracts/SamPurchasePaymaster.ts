import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/account/SamPurchasePaymaster.sol:SamPurchasePaymaster", [
  requiredEnv("ENTRY_POINT_ADDRESS"),
  requiredEnv("ESCROW_ADDRESS"),
  requiredEnv("SPONSOR_ADDRESS"),
  requiredEnv("MAX_SPONSORED_COST_WEI"),
]);
