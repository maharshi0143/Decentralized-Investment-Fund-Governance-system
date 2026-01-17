try {
    const pkg = require("@openzeppelin/contracts/package.json");
    console.log("Found OpenZeppelin:", pkg.version);
} catch (e) {
    console.error("Failed to require OpenZeppelin:", e.message);
}
