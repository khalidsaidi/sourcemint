// Addresses the page reads. `bait` stays null until that network has a deployed contract.
window.BAIT_CONFIG = {
  base: {
    chainId: 8453,
    explorer: "https://basescan.org",
    token: "0x914F6b6a0DaD39A3CB932dcf4D1af885C7c08EeB",
    bait: "0x764009F0b702b1D8a233452ea1c4701A5Dd8e68d",
    rpcs: ["https://mainnet.base.org", "https://base-rpc.publicnode.com", "https://base.drpc.org"],
  },
  sepolia: {
    chainId: 11155111,
    explorer: "https://sepolia.etherscan.io",
    token: "0xd5096c8F7a8a414c7A2873e571C47E863F7c0476",
    bait: "0xA4111e68e77DA7eaC94eb81170Ab6CfC6F7aBe7D",
    rpcs: ["https://ethereum-sepolia-rpc.publicnode.com", "https://sepolia.drpc.org", "https://sepolia.gateway.tenderly.co"],
  },
};
