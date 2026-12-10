import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/tokens/SamCoin.sol:SamCoin", [
  requiredEnv("INITIAL_OWNER_ADDRESS"),
  requiredEnv("INITIAL_SUPPLY_BASE_UNITS"),
]);
