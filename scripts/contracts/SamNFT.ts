import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/tokens/SamNFT.sol:SamNFT", [
  requiredEnv("INITIAL_OWNER_ADDRESS"),
]);
