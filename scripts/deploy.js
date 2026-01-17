const hre = require("hardhat");

async function main() {
    const [deployer] = await hre.ethers.getSigners();
    console.log("Deploying contracts with the account:", deployer.address);

    // 1. Deploy Treasury
    const Treasury = await hre.ethers.getContractFactory("Treasury");
    const treasury = await Treasury.deploy();
    await treasury.waitForDeployment(); // Hardhat v6 / Ethers v6 syntax?
    // Check Ethers version. Hardhat Toolbox uses Ethers v6.
    // In Ethers v6: waitForDeployment() + getAddress() or target.
    console.log("Treasury deployed to:", await treasury.getAddress());

    // 2. Deploy Token
    const CVDToken = await hre.ethers.getContractFactory("CVDToken");
    const token = await CVDToken.deploy(await treasury.getAddress());
    await token.waitForDeployment();
    console.log("CVDToken deployed to:", await token.getAddress());

    // 3. Deploy Timelock (DAOExecutor)
    const minDelay = 0;
    const DAOExecutor = await hre.ethers.getContractFactory("DAOExecutor");
    const timelock = await DAOExecutor.deploy(
        minDelay,
        [],
        [],
        deployer.address // Admin
    );
    await timelock.waitForDeployment();
    console.log("Timelock deployed to:", await timelock.getAddress());

    // 4. Deploy Governor
    const CryptoVenturesDAO = await hre.ethers.getContractFactory("CryptoVenturesDAO");
    const governor = await CryptoVenturesDAO.deploy(
        await token.getAddress(),
        await timelock.getAddress()
    );
    await governor.waitForDeployment();
    console.log("Governor deployed to:", await governor.getAddress());

    // 5. Setup Roles

    // Treasury Roles
    const EXECUTOR_ROLE = await treasury.EXECUTOR_ROLE();
    const TOKEN_ROLE = await treasury.TOKEN_ROLE();

    await treasury.grantRole(EXECUTOR_ROLE, await timelock.getAddress());
    await treasury.grantRole(TOKEN_ROLE, await token.getAddress());
    console.log("Treasury roles granted");

    // Timelock Roles
    const PROPOSER_ROLE = await timelock.PROPOSER_ROLE();
    const EXEC_ROLE = await timelock.EXECUTOR_ROLE();

    // Governor can propose
    await timelock.grantRole(PROPOSER_ROLE, await governor.getAddress());

    // Anyone can execute
    await timelock.grantRole(EXEC_ROLE, "0x0000000000000000000000000000000000000000");

    console.log("Timelock roles granted");

    // Verify setup
    console.log("Deployment and Setup Complete");

    // --- SEEDING STATE ---
    console.log("\n--- Seeding Test State ---");


    const [, user1, user2] = await ethers.getSigners();
    const amount = ethers.parseEther("5000"); // 5000 Tokens

    await token.connect(deployer).deposit({ value: amount });
    await token.connect(user1).deposit({ value: amount });

    console.log(`Deposited 5000 ETH for Deployer and User1`);

    // Delegate to self to activate voting power
    await token.connect(deployer).delegate(deployer.address);
    await token.connect(user1).delegate(user1.address);
    console.log("Delegated votes to self");

    // 2. Create a Mock Proposal (Operational)
    const transferCalldata = treasury.interface.encodeFunctionData("setAllocation", [
        ethers.keccak256(ethers.toUtf8Bytes("OP_EXPENSE")),
        ethers.parseEther("100")
    ]);

    console.log("Creating Operational Proposal...");
    await governor.proposeTyped(
        [treasury.target],
        [0],
        [transferCalldata],
        "Proposal #1: Set Op Expense Allocation",
        0 // Operational
    );
    console.log("Proposal Created");

    console.log("--- Seeding Complete ---\n");
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
