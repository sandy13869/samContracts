import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/account/SamBuyerAccount.sol:SamBuyerAccount", [
  requiredEnv("ENTRY_POINT_ADDRESS"),
  requiredEnv("BUYER_SIGNER_ADDRESS"),
]);
