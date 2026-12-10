import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/account/SamBuyerFactory.sol:SamBuyerFactory", [
  requiredEnv("ENTRY_POINT_ADDRESS"),
]);
