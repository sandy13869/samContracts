import { configVariable, defineConfig } from "hardhat/config";
import hardhatVerify from "@nomicfoundation/hardhat-verify";
import { createRequire } from 'module';
const require = createRequire(import.meta.url);
import { defineConfig } from "hardhat/config";
import { definePlugin } from "hardhat/plugins";
import hardhatEthers from "@nomicfoundation/hardhat-ethers";

const filterDependencyWarnings = definePlugin({
  id: "sam-filter-dependency-warnings",
  hookHandlers: {
    solidity: async () => ({
      default: async () => ({
        async getCompilationJobErrors(context, job, output, next) {
          const diagnostics = await next(context, job, output);
          return diagnostics.filter((diagnostic) => {
            const source = diagnostic.formattedMessage?.match(/^\s*-->\s+([^\n]+)/m)?.[1];
            const fromOpenZeppelin4 = /(?:^|[\\/])node_modules[\\/]@openzeppelin[\\/]contracts[\\/]/.test(source ?? "");
            const knownDeprecation =
              diagnostic.message.includes('"error" will be promoted to keyword') ||
              diagnostic.message.includes("Natspec memory-safe-assembly special comment");
            return !(diagnostic.severity === "warning" && fromOpenZeppelin4 && knownDeprecation);
          });
        },
      }),
    }),
  },
});

export default defineConfig({
  plugins: [hardhatEthers, hardhatVerify, filterDependencyWarnings],
  verify: {
    etherscan: { apiKey: configVariable("ETHERSCAN_API_KEY") },
  },
  solidity: {
    version: "0.8.39",
    settings: {
      viaIR: true,
      optimizer: { enabled: true, runs: 200 },
    },
  },
});     
