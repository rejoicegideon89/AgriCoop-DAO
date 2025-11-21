
import { describe, expect, it } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const wallet1 = accounts.get("wallet_1")!;
const wallet2 = accounts.get("wallet_2")!;
const contractName = "AgriCoop-DAO";

describe("AgriCoop-DAO Insurance System Tests", () => {
  it("ensures simnet is well initialised", () => {
    expect(simnet.blockHeight).toBeDefined();
  });

  describe("Member Management", () => {
    it("allows users to join DAO", () => {
      const result = simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      expect(result.result).toBeOk(Cl.bool(true));
    });
  });

  describe("Insurance System - Premium Calculation", () => {
    it("calculates premium correctly for crop insurance", () => {
      const result = simnet.callReadOnlyFn(
        contractName, 
        "calculate-premium", 
        [Cl.uint(1), Cl.uint(10000)], 
        wallet1
      );
      expect(result.result).toBeOk(Cl.uint(500)); // 5% of 10000
    });

    it("calculates premium correctly for equipment insurance", () => {
      const result = simnet.callReadOnlyFn(
        contractName,
        "calculate-premium", 
        [Cl.uint(2), Cl.uint(10000)], 
        wallet1
      );
      expect(result.result).toBeOk(Cl.uint(800)); // 8% of 10000
    });

    it("calculates premium correctly for livestock insurance", () => {
      const result = simnet.callReadOnlyFn(
        contractName,
        "calculate-premium", 
        [Cl.uint(3), Cl.uint(10000)], 
        wallet1
      );
      expect(result.result).toBeOk(Cl.uint(600)); // 6% of 10000
    });

    it("rejects premium calculation for invalid coverage type", () => {
      const result = simnet.callReadOnlyFn(
        contractName,
        "calculate-premium", 
        [Cl.uint(4), Cl.uint(10000)], // Invalid coverage type
        wallet1
      );
      expect(result.result).toBeErr(Cl.error(Cl.uint(115))); // ERR-INVALID-COVERAGE-TYPE
    });
  });

  describe("Insurance System - Basic Functionality", () => {
    it("retrieves insurance pool balance initially empty", () => {
      const result = simnet.callReadOnlyFn(
        contractName,
        "get-insurance-pool-balance",
        [],
        wallet1
      );
      expect(result.result).toBeUint(0); // Initially empty
    });

    it("allows member to purchase insurance policy and updates pool", () => {
      // Join DAO as member first
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      
      // Transfer STX to member for premium payment
      simnet.transferSTX(10000, deployer, wallet1);
      
      const result = simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        [Cl.uint(1), Cl.uint(5000), Cl.uint(1000)], // Crop insurance, 5000 coverage, 1000 blocks duration
        wallet1
      );
      expect(result.result).toBeOk(Cl.uint(1)); // First policy ID
      
      const poolResult = simnet.callReadOnlyFn(
        contractName,
        "get-insurance-pool-balance",
        [],
        wallet1
      );
      expect(poolResult.result).toBeUint(250); // 5% of 5000
    });

    it("rejects policy purchase with invalid coverage type", () => {
      // Join DAO as member first
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      simnet.transferSTX(10000, deployer, wallet1);
      
      const result = simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        [Cl.uint(0), Cl.uint(5000), Cl.uint(1000)], // Invalid coverage type
        wallet1
      );
      expect(result.result).toBeErr(Cl.uint(115)); // ERR-INVALID-COVERAGE-TYPE
    });

    it("allows member to file claim on valid policy", () => {
      // Setup: Join DAO and purchase policy
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      simnet.transferSTX(10000, deployer, wallet1);
      simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        [Cl.uint(1), Cl.uint(5000), Cl.uint(1000)],
        wallet1
      );

      // File claim
      const result = simnet.callPublicFn(
        contractName,
        "file-insurance-claim",
        [Cl.uint(1), Cl.stringAscii("Storm damage"), Cl.uint(2000)], // Policy 1, claim type, amount
        wallet1
      );
      expect(result.result).toBeOk(Cl.uint(1)); // First claim ID
    });

    it("allows admin to process claims", () => {
      // Setup: Join DAO, purchase policy, and file claim
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      simnet.transferSTX(10000, deployer, wallet1);
      simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        [Cl.uint(1), Cl.uint(5000), Cl.uint(1000)],
        wallet1
      );
      simnet.callPublicFn(
        contractName,
        "file-insurance-claim",
        [Cl.uint(1), Cl.stringAscii("Valid claim"), Cl.uint(200)],
        wallet1
      );

      // Admin approves claim
      const result = simnet.callPublicFn(
        contractName,
        "process-insurance-claim",
        [Cl.uint(1), Cl.bool(true)], // Claim ID 1, approve = true
        deployer // Admin account
      );
      expect(result.result).toBeOk(Cl.bool(true));
    });

    it("rejects claim processing by non-admin", () => {
      // Setup: Join DAO, purchase policy, and file claim
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      simnet.transferSTX(10000, deployer, wallet1);
      simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        [Cl.uint(1), Cl.uint(5000), Cl.uint(1000)],
        wallet1
      );
      simnet.callPublicFn(
        contractName,
        "file-insurance-claim",
        [Cl.uint(1), Cl.stringAscii("Unauthorized"), Cl.uint(2000)],
        wallet1
      );

      // Non-admin tries to process claim
      const result = simnet.callPublicFn(
        contractName,
        "process-insurance-claim",
        [Cl.uint(1), Cl.bool(true)],
        wallet2 // Non-admin account
      );
      expect(result.result).toBeErr(Cl.uint(100)); // ERR-NOT-AUTHORIZED
    });
  });
});
