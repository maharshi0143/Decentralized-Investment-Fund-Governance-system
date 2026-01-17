const { expect } = require("chai");
const { ethers } = require("hardhat");
const { time, mine } = require("@nomicfoundation/hardhat-toolbox/network-helpers");

describe("CryptoVenturesDAO Governance", function () {
    let treasury, token, timelock, governor;
    let owner, alice, bob, charlie;
    let EXECUTOR_ROLE, PROPOSER_ROLE, TOKEN_ROLE;

    before(async function () {
        [owner, alice, bob, charlie] = await ethers.getSigners();
    });

    beforeEach(async function () {
        // 1. Treasury
        const Treasury = await ethers.getContractFactory("Treasury");
        treasury = await Treasury.deploy();
        await treasury.waitForDeployment(); // Ethers v6

        // 2. Token
        const CVDToken = await ethers.getContractFactory("CVDToken");
        token = await CVDToken.deploy(await treasury.getAddress());
        await token.waitForDeployment();

        // 3. Timelock
        const DAOExecutor = await ethers.getContractFactory("DAOExecutor");
        timelock = await DAOExecutor.deploy(0, [], [], owner.address); // MinDelay 0
        await timelock.waitForDeployment();

        // 4. Governor
        const CryptoVenturesDAO = await ethers.getContractFactory("CryptoVenturesDAO");
        governor = await CryptoVenturesDAO.deploy(await token.getAddress(), await timelock.getAddress());
        await governor.waitForDeployment();

        // Roles
        EXECUTOR_ROLE = await treasury.EXECUTOR_ROLE();
        TOKEN_ROLE = await treasury.TOKEN_ROLE();
        const TIMELOCK_PROPOSER = await timelock.PROPOSER_ROLE();
        const TIMELOCK_EXECUTOR = await timelock.EXECUTOR_ROLE();

        // Setup Treasury
        await treasury.grantRole(EXECUTOR_ROLE, await timelock.getAddress());
        await treasury.grantRole(TOKEN_ROLE, await token.getAddress());

        // Setup Timelock
        await timelock.grantRole(TIMELOCK_PROPOSER, await governor.getAddress());
        await timelock.grantRole(TIMELOCK_EXECUTOR, ethers.ZeroAddress); // Open execution
    });

    describe("Token & Voting Power", function () {
        it("Should mint tokens 1:1 for ETH and calculate Quadratic Voting Power", async function () {
            const amount = ethers.parseEther("100");

            // Alice deposits 100 ETH
            await token.connect(alice).deposit({ value: amount });
            expect(await token.balanceOf(alice.address)).to.equal(amount);

            // Check Treasury Balance
            expect(await ethers.provider.getBalance(await treasury.getAddress())).to.equal(amount);

            // Alice delegates to herself to activate checkpoints
            await token.connect(alice).delegate(alice.address);

            // Check Voting Power. Sqrt(100 ETH).
            // 100 * 10^18. Sqrt is 10 * 10^9.
            const expectedVotes = BigInt(Math.sqrt(Number(amount)));
            // Note: JS BigInt Math.sqrt? No.
            // We can approximate or use exact check if number is small, but 10^18 is large.
            // Let's rely on contract logic.
            // 100e18 -> sqrt(100) * sqrt(1e18) = 10 * 1e9.
            // 1e18 square root is 1e9.

            const votes = await token.getVotes(alice.address);
            const expected = BigInt("10000000000"); // 10 * 10^9
            expect(votes).to.equal(expected);
        });

        it("Should reduce whale dominance", async function () {
            // Alice: 100 ETH
            // Bob: 400 ETH
            // Vote ratio should be 1:2 (Sqrt(100):Sqrt(400) = 10:20), not 1:4.

            await token.connect(alice).deposit({ value: ethers.parseEther("100") });
            await token.connect(bob).deposit({ value: ethers.parseEther("400") });

            await token.connect(alice).delegate(alice.address);
            await token.connect(bob).delegate(bob.address);

            const vAlice = await token.getVotes(alice.address);
            const vBob = await token.getVotes(bob.address);

            expect(vBob).to.equal(vAlice * 2n);
        });
    });

    describe("Governance Proposal Lifecycle", function () {
        it("Should execute a HighConviction proposal with 7 day delay", async function () {
            // Setup: Fund Treasury with some extra ETH via Alice
            await token.connect(alice).deposit({ value: ethers.parseEther("1000") });
            await token.connect(alice).delegate(alice.address); // 31.6 * 10^9 votes

            // Grant allocation? Timelock needs to do it. But we can ignore allocation check if we transfer directly?
            // No, releaseFunds checks allocation.
            // We need a proposal to Set Allocations first! Or we use `setAllocation` via proposal.

            const target = await treasury.getAddress();
            const TreasuryIF = await ethers.getContractFactory("Treasury");
            const calldata = TreasuryIF.interface.encodeFunctionData("setAllocation", [
                ethers.keccak256(ethers.toUtf8Bytes("HIGH_CONVICTION")),
                ethers.parseEther("50")
            ]);

            const description = "Set Allocation";

            // Create Proposal
            // Type 2: HighConviction
            const tx = await governor.connect(alice).proposeTyped(
                [target], [0], [calldata], description, 2
            );
            const receipt = await tx.wait();
            const log = receipt.logs.find(l => l.fragment && l.fragment.name === 'ProposalCreated');
            const proposalId = log.args[0];

            // Mine blocks to reach Active state
            await mine(await governor.votingDelay() + 1n);

            // Vote
            await governor.connect(alice).castVote(proposalId, 1); // For

            // Mine to end voting
            await mine(await governor.votingPeriod() + 1n);

            // Queue
            await governor.queue([target], [0], [calldata], ethers.keccak256(ethers.toUtf8Bytes(description)));

            // Check Queue Delay
            // HighConviction = 7 days.
            // Try to execute immediately -> Revert
            await expect(
                governor.execute([target], [0], [calldata], ethers.keccak256(ethers.toUtf8Bytes(description)))
            ).to.be.reverted; // TimelockUnexpectedOperation? Or TimelockNotReady

            // Move time 3 days -> Still fail
            await time.increase(3 * 24 * 3600);
            await expect(
                governor.execute([target], [0], [calldata], ethers.keccak256(ethers.toUtf8Bytes(description)))
            ).to.be.reverted;

            // Move time another 4 days -> Success
            await time.increase(4 * 24 * 3600 + 100);
            await governor.execute([target], [0], [calldata], ethers.keccak256(ethers.toUtf8Bytes(description)));

            // Verify Allocation
            const alloc = await treasury.allocations(ethers.keccak256(ethers.toUtf8Bytes("HIGH_CONVICTION")));
            expect(alloc).to.equal(ethers.parseEther("50"));
        });
    });
});
