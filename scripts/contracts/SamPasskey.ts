import { deployOrVerify, requiredEnv } from "../lib/deployment.js";

await deployOrVerify("contracts/account/SamPasskey.sol:SamPasskey", [
  requiredEnv("PASSKEY_X"),
  requiredEnv("PASSKEY_Y"),
  requiredEnv("PASSKEY_RP_ID_HASH"),
]);
