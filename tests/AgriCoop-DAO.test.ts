
import { describe, expect, it } from "vitest";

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
      expect(result.result).toBeOk(true);
    });
  });

  describe("Insurance System - Premium Calculation", () => {
    it("calculates premium correctly for crop insurance", () => {
      const result = simnet.callReadOnlyFn(
        contractName, 
        "calculate-premium", 
        ["u1", "u10000"], 
        wallet1
      );
      expect(result.result).toBeOk("u500"); // 5% of 10000
    });

    it("calculates premium correctly for equipment insurance", () => {
      const result = simnet.callReadOnlyFn(
        contractName,
        "calculate-premium", 
        ["u2", "u10000"], 
        wallet1
      );
      expect(result.result).toBeOk("u800"); // 8% of 10000
    });

    it("calculates premium correctly for livestock insurance", () => {
      const result = simnet.callReadOnlyFn(
        contractName,
        "calculate-premium", 
        ["u3", "u10000"], 
        wallet1
      );
      expect(result.result).toBeOk("u600"); // 6% of 10000
    });

    it("rejects premium calculation for invalid coverage type", () => {
      const result = simnet.callReadOnlyFn(
        contractName,
        "calculate-premium", 
        ["u4", "u10000"], // Invalid coverage type
        wallet1
      );
      expect(result.result).toBeErr("u115"); // ERR-INVALID-COVERAGE-TYPE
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
        ["u1", "u5000", "u1000"], // Crop insurance, 5000 coverage, 1000 blocks duration
        wallet1
      );
      expect(result.result).toBeOk("u1"); // First policy ID
      
      // Verify pool balance increased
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
        ["u0", "u5000", "u1000"], // Invalid coverage type
        wallet1
      );
      expect(result.result).toBeErr("u115"); // ERR-INVALID-COVERAGE-TYPE
    });

    it("allows member to file claim on valid policy", () => {
      // Setup: Join DAO and purchase policy
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      simnet.transferSTX(10000, deployer, wallet1);
      simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        ["u1", "u5000", "u1000"],
        wallet1
      );

      // File claim
      const result = simnet.callPublicFn(
        contractName,
        "file-insurance-claim",
        ["u1", "'Storm damage'", "u2000"], // Policy 1, claim type, amount
        wallet1
      );
      expect(result.result).toBeOk("u1"); // First claim ID
    });

    it("allows admin to process claims", () => {
      // Setup: Join DAO, purchase policy, and file claim
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      simnet.transferSTX(10000, deployer, wallet1);
      simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        ["u1", "u5000", "u1000"],
        wallet1
      );
      simnet.callPublicFn(
        contractName,
        "file-insurance-claim",
        ["u1", "'Valid claim'", "u200"],
        wallet1
      );

      // Admin approves claim
      const result = simnet.callPublicFn(
        contractName,
        "process-insurance-claim",
        ["u1", "true"], // Claim ID 1, approve = true
        deployer // Admin account
      );
      expect(result.result).toBeOk(true);
    });

    it("rejects claim processing by non-admin", () => {
      // Setup: Join DAO, purchase policy, and file claim
      simnet.callPublicFn(contractName, "join-dao", [], wallet1);
      simnet.transferSTX(10000, deployer, wallet1);
      simnet.callPublicFn(
        contractName,
        "purchase-insurance-policy",
        ["u1", "u5000", "u1000"],
        wallet1
      );
      simnet.callPublicFn(
        contractName,
        "file-insurance-claim",
        ["u1", "'Unauthorized'", "u2000"],
        wallet1
      );

      // Non-admin tries to process claim
      const result = simnet.callPublicFn(
        contractName,
        "process-insurance-claim",
        ["u1", "true"],
        wallet2 // Non-admin account
      );
      expect(result.result).toBeErr("u100"); // ERR-NOT-AUTHORIZED
    });
  });
});
